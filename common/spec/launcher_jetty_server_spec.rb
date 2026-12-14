# frozen_string_literal: true

require 'tmpdir'
require 'net/http'
require_relative '../config/config-distribution'

# launcher/lib is filled by `build/run bootstrap-downloads`
Dir[File.expand_path('../../launcher/lib/*.jar', __dir__)].each { |jar| require jar }

JETTY_SERVER_RB = File.expand_path('../../launcher/jetty_server.rb', __dir__)
# Its methods land in a module instead of on Object, so they can't leak into other specs
LauncherJettyServer = Module.new { module_eval(File.read(JETTY_SERVER_RB), JETTY_SERVER_RB) }

describe 'Launcher Jetty server' do
  let(:launcher) { Object.new.extend(LauncherJettyServer) }
  let(:data_directory) { Dir.mktmpdir.tap { |dir| File.write(File.join(dir, 'jetty_shutdown.dat'), 'token') } }
  let(:assets_directory) { Dir.mktmpdir.tap { |dir| File.write(File.join(dir, 'app.js'), 'ok') } }
  let(:use_shutdown_handler) { true }
  let(:servers) { [] }

  before do
    allow(AppConfig).to receive(:[]).and_call_original
    allow(AppConfig).to receive(:[]).with(:data_directory).and_return(data_directory)
    allow(AppConfig).to receive(:[]).with(:use_jetty_shutdown_handler).and_return(use_shutdown_handler)
    allow(AppConfig).to receive(:[]).with(:jetty_shutdown_path).and_return('/aspace-stop')
  end

  after do
    servers.each(&:stop)
    FileUtils.rm_rf([data_directory, assets_directory])
  end

  def start(*webapps)
    server = launcher.start_server(0, *webapps)
    servers << server
    server
  end

  def url(server, path = '/')
    URI("http://localhost:#{server.connectors.first.local_port}#{path}")
  end

  def wait_until_stopped(server)
    50.times do
      return true if server.stopped?

      sleep 0.1
    end
    false
  end

  it 'serves files from existing static directories' do
    server = start({ static_dirs: [assets_directory, File.join(data_directory, 'missing')], path: '/assets' })

    expect(Net::HTTP.get_response(url(server, '/assets/app.js')).body).to eq('ok')
  end

  context 'when none of the static directories exist' do
    let(:use_shutdown_handler) { false }

    it 'registers no static context' do
      server = start({ static_dirs: [File.join(data_directory, 'missing')], path: '/assets' })

      expect(server.handler.handlers.size).to eq(0)
      expect(Net::HTTP.get_response(url(server, '/assets/app.js')).code).to eq('404')
    end
  end

  describe '#stop_server' do
    it 'shuts the server down through the configured shutdown path' do
      server = start({ static_dirs: [assets_directory], path: '/assets' })

      expect { launcher.stop_server(url(server)) }.to output(/shutting down/).to_stdout
      expect(wait_until_stopped(server)).to be(true)
    end

    it 'reports the status and leaves the server running when the token is wrong' do
      server = start({ static_dirs: [assets_directory], path: '/assets' })
      File.write(File.join(data_directory, 'jetty_shutdown.dat'), 'wrong')

      expect { launcher.stop_server(url(server)) }.to output(/Shutdown returned: 401/).to_stdout
      expect(Net::HTTP.get_response(url(server, '/assets/app.js')).code).to eq('200')
    end
  end

  describe '#stop' do
    it 'stops every enabled server, OAI included, then exits' do
      allow(launcher).to receive(:stop_server)
      allow(java.lang.System).to receive(:exit)

      launcher.stop

      %i[frontend_url public_url docs_url indexer_url oai_url backend_url].each do |setting|
        expect(launcher).to have_received(:stop_server).with(URI(AppConfig[setting]))
      end
      expect(java.lang.System).to have_received(:exit).with(0)
    end
  end
end
