require 'jruby'
require 'securerandom'
require 'uri'
require 'ashttp'

$server_prepare_hooks = []


# Add a new hook that will be called as a Jetty server is prepared.
# Each hook will be called with:
#
#   hook.call(server, port, [{:war => '/path/to/app.war', :path => '/uri'}, ...])
#
# Nothing uses this feature by default, but you could use it for performing
# further configuration on the Jetty server object (such as sizing thread pools)
# by adding a hook from code in your ASPACE_LAUNCHER_BASE/launcher_rc.rb file.
def add_server_prepare_hook(callback)
  $server_prepare_hooks << callback
end


def start_server(port, *webapps)
  server = org.eclipse.jetty.server.Server.new

  configuration = org.eclipse.jetty.server.HttpConfiguration.new
  configuration.request_header_size = AppConfig[:jetty_request_buffer_size_bytes] || 64 * 1024
  configuration.response_header_size = AppConfig[:jetty_response_buffer_size_bytes] || 64 * 1024
  # The JSONModel client escapes "/" inside IDs (e.g. POST /users/admin%2Flogin
  # from the staff UI). Jetty 10's default URI compliance allowed encoded path
  # separators; Jetty 12's rejects them with "400: Ambiguous URI path separator".
  # Allow only that violation, on top of Jetty 12's default.
  configuration.uri_compliance = org.eclipse.jetty.http.UriCompliance::DEFAULT.with(
    "ARCHIVESSPACE", org.eclipse.jetty.http.UriCompliance::Violation::AMBIGUOUS_PATH_SEPARATOR)
  configuration.send_date_header
  configuration.send_server_version
  configuration.send_xpowered_by

  http = org.eclipse.jetty.server.HttpConnectionFactory.new(configuration)
  connector = org.eclipse.jetty.server.ServerConnector.new(server, http)
  connector.port = port
  server.add_connector(connector)

  contexts = webapps.filter_map do |webapp|
    if webapp[:war]
      # Jetty 12 EE8 environment (javax.servlet 4, needed by jruby-rack).
      context = org.eclipse.jetty.ee8.webapp.WebAppContext.new
      context.server = server
      context.context_path = webapp[:path]
      context.war = webapp[:war]

      # EE8 contexts are nested-API handlers; the server tree takes their core handler.
      context.get
    elsif webapp[:static_dirs]
      # Every enabled plugin is listed, with or without an assets directory; skip the
      # missing ones so Jetty doesn't warn about each one and check it on every request.
      handlers = Array(webapp[:static_dirs]).select { |dir| File.directory?(dir) }.map do |static_dir|
        handler = org.eclipse.jetty.server.handler.ResourceHandler.new
        handler.base_resource_as_string = static_dir
        handler.dir_allowed = false

        handler
      end
      next if handlers.empty?

      ctx = org.eclipse.jetty.server.handler.ContextHandler.new(webapp[:path])
      ctx.handler = org.eclipse.jetty.server.Handler::Sequence.new(handlers)

      ctx
    else
      raise "Unrecognised webapp definition: #{webapp.inspect}"
    end
  end

  collection = org.eclipse.jetty.server.handler.ContextHandlerCollection.new
  collection.handlers = contexts
  server.handler = collection

  # this establishes a shutdown port on jetty. use the context xkcd so there is
  # little change of this overlapping on a server
  # posting to /xkcd/shutdown?token= will stop that jetty instance
  if AppConfig[:use_jetty_shutdown_handler]
    server.handler = org.eclipse.jetty.server.handler.ShutdownHandler.new(collection,
                                                                          "#{AppConfig[:jetty_shutdown_path]}/shutdown",
                                                                          generate_secret_for("jetty_shutdown"),
                                                                          false)
  end

  $server_prepare_hooks.each do |hook|
    hook.call(server, port, webapps)
  end

  # Each WAR gets a WebAppClassLoader whose parent is JRuby's class loader.
  # Jetty 12 creates that loader during startup, with the thread's context
  # class loader as its parent, so set that for the duration of the start.
  # (Passing our own WebAppClassLoader in up front, as under Jetty 10, makes
  # Jetty 12 look up its own classes through it, where they are hidden.)
  thread = java.lang.Thread.current_thread
  original_loader = thread.context_class_loader
  begin
    thread.context_class_loader = JRuby.runtime.jruby_class_loader
    server.start
  ensure
    thread.context_class_loader = original_loader
  end

  server
end


def generate_secret_for(secret)
  file = File.join(AppConfig[:data_directory], "#{secret}.dat")

  if !File.exist?(file)
    File.write(file, SecureRandom.hex)

    puts "****"
    puts "**** INFO: Generated a secret key for AppConfig[:#{secret}]"
    puts "****       and stored it in #{file}."
    puts "****"
    unless secret == "shutdown"
      puts "**** If you're running ArchivesSpace in a clustered setup, you will"
      puts "**** need to make sure that all instances share the same value for this"
      puts "**** setting.  You can do that by setting a value for AppConfig[:#{secret}]"
      puts "**** in your config.rb file."
      puts "****"
    end
    puts ""
  end

  File.read(file)
end


def stop_server(uri)
  puts "Stopping : #{uri.to_s}"

  shutdown_uri = uri.clone
  shutdown_uri.path = "#{AppConfig[:jetty_shutdown_path]}/shutdown"
  # Jetty 12's ShutdownHandler reads the token from the query string only
  shutdown_uri.query = URI.encode_www_form('token' => generate_secret_for("jetty_shutdown"))
  response = ASHTTP.post_form(shutdown_uri, {})

  case response.code
  when '200'
    puts "#{uri} shutting down"
  when '404'
    puts "Jetty Shutdown handler does not exist"
  else
    puts "Jetty Shutdown error on #{uri}"
    puts "Shutdown returned: #{response.code}"
    puts response.body
  end
rescue Errno::ECONNREFUSED, SocketError, EOFError => se
  # A little odd, but when jetty shutdowns it just shutsdown and no response is
  # sent. Some jrubys handle this differently, but most raise either a
  # Connection, socket, or a rbuff_fill execption. When this happens, we can
  # assume the shutdown has worked.
  puts "#{uri.to_s} not running"
rescue Exception => e
  # Server is possibly still running so overall shutdown may fail
  puts "Unexpected shutdown error"
  puts e.inspect
end


def stop
  if AppConfig[:use_jetty_shutdown_handler]
    stop_server(URI(AppConfig[:frontend_url])) if AppConfig[:enable_frontend]
    stop_server(URI(AppConfig[:public_url])) if AppConfig[:enable_public]
    stop_server(URI(AppConfig[:docs_url])) if AppConfig[:enable_docs]
    stop_server(URI(AppConfig[:indexer_url])) if AppConfig[:enable_indexer]
    stop_server(URI(AppConfig[:oai_url])) if AppConfig[:enable_oai]
    stop_server(URI(AppConfig[:backend_url])) if AppConfig[:enable_backend]
    pid_file = File.join(AppConfig[:data_directory], ".archivesspace.pid" )
    FileUtils.rm(pid_file) if File.exist?(pid_file)
    java.lang.System.exit(0)
  else
    puts "****"
    puts "AppConfig[:use_jetty_shutdown_handler] has not been set. "
    puts "To use this shutdown command, you must update the config.rb file."
    puts "****"
  end
rescue => e
  puts "There has been an error issueing shutdown to Jetty."
  puts e.inspect
end
