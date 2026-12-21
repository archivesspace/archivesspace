# Drop all environment variables so they don't interfere with our war file gem loading.
java.lang.System.set_property("aspace.launcher.base", ENV['ASPACE_LAUNCHER_BASE'])

require 'jruby'
require 'aspace_gems'
ASpaceGems.setup

require_relative 'launcher_init'
require 'asutils'
require 'fileutils'
require 'securerandom'
require 'uri'
require_relative 'jetty_server'


def main
  # Jetty logs through slf4j-jdk14 (common/lib) to java.util.logging. Keep the
  # logger references: java.util.logging only holds loggers weakly, and a
  # collected logger loses its level.
  $quiet_jetty_loggers = ["org.eclipse.jetty.ee8.webapp", "org.eclipse.jetty.server.handler"].map do |name|
    java.util.logging.Logger.get_logger(name).tap { |logger| logger.level = java.util.logging.Level::WARNING }
  end


  String tempdir = File.join(AppConfig[:data_directory], "tmp")

  FileUtils.mkdir_p(tempdir)

  java.lang.System.set_property("java.io.tmpdir", tempdir)

  [:search_user_secret, :public_user_secret, :staff_user_secret].each do |property|
    if !AppConfig.has_key?(property)
      java.lang.System.set_property("aspace.config.#{property}", SecureRandom.hex)
    end
  end

  cookie_secrets = [:frontend_cookie_secret, :public_cookie_secret].each do |secret|
    if !AppConfig.has_key?("#{secret}".intern)
      java.lang.System.set_property("aspace.config.#{secret}",
                                    generate_secret_for(secret))
    end
  end

  servers = []

  begin
    aspace_base = java.lang.System.get_property("ASPACE_LAUNCHER_BASE")
    servers << start_server(URI(AppConfig[:backend_url]).port, {:war => File.join(aspace_base, 'wars', 'backend.war'), :path => '/'}) if AppConfig[:enable_backend]

    servers << start_server(URI(AppConfig[:indexer_url]).port,
                 {:war => File.join(aspace_base, 'wars', 'indexer.war'), :path => '/aspace-indexer'}) if AppConfig[:enable_indexer]

    servers << start_server(URI(AppConfig[:frontend_url]).port,
                 {:war => File.join(aspace_base, 'wars', 'frontend.war'), :path => '/'},
                 {:static_dirs => ASUtils.find_local_directories("frontend/assets"),
                       :path => "#{AppConfig[:frontend_proxy_prefix]}assets"}) if AppConfig[:enable_frontend]

    servers << start_server(URI(AppConfig[:public_url]).port,
                 {:war => File.join(aspace_base, 'wars', 'public.war'), :path => '/'},
                 {:static_dirs => ASUtils.find_local_directories("public/assets"),
                        :path => "#{AppConfig[:public_proxy_prefix]}assets"}) if AppConfig[:enable_public]

    servers << start_server(URI(AppConfig[:docs_url]).port,
                 {:static_dirs => File.join(aspace_base, "docs", "_site"), :path => '/archivesspace'}) if AppConfig[:enable_docs]

    servers << start_server(URI(AppConfig[:oai_url]).port,
                 {:war => File.join(aspace_base, 'wars', 'oai.war'), :path => '/'}) if AppConfig[:enable_oai]


  rescue
    # If anything fails on startup, dump a diagnostic file.
    ASUtils.dump_diagnostics($!)
  end

  puts <<~EOF
    ************************************************************
      Welcome to ArchivesSpace!
      You can now point your browser to #{AppConfig[:frontend_url]}
    ************************************************************
  EOF

  servers.first&.join
end


launcher_rc = File.join(java.lang.System.get_property("ASPACE_LAUNCHER_BASE"), "launcher_rc.rb")

if java.lang.System.get_property("ASPACE_LAUNCHER_BASE") && File.exist?(launcher_rc)
  load File.absolute_path(launcher_rc)
end


if ARGV[0] == 'stop'
  stop
else
  main
end
