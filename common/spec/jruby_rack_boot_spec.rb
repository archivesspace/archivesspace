# frozen_string_literal: true

# jruby-rack runs Bundler.setup, before ASpaceGems.setup, when boot.rb looks like the Rails default
# (default_rails_bundler_boot?): the WARs fail with GemNotFound. The devserver skips jruby-rack.
describe 'Rails config/boot.rb under jruby-rack' do
  # the same check as jruby-rack 1.3.1 default_rails_bundler_boot?
  def jruby_rack_preboots_bundler?(content)
    %r{^\s*require\s+["']bundler/setup["']} =~ content &&
      %r{Bundler\.setup} !~ content &&
      %r{BUNDLE_WITHOUT} !~ content
  end

  %w[frontend public].each do |app|
    it "keeps #{app}/config/boot.rb out of jruby-rack's Bundler pre-boot" do
      boot_rb = File.expand_path("../../#{app}/config/boot.rb", __dir__)
      # only the code counts: a comment mentioning Bundler.setup must not be what keeps the pre-boot away
      code = File.readlines(boot_rb).grep_v(/^\s*#/).join

      expect(jruby_rack_preboots_bundler?(code)).to be_falsy
      expect(code).to match(/ASpaceGems\.setup.*Bundler\.setup/m)
    end
  end
end

# jruby-rack >= 1.3 runs Bundler.setup for plain Rack apps too, before config.ru gets to call ASpaceGems.setup.
describe 'Rack app WARs under jruby-rack' do
  %w[backend indexer oai].each do |app|
    it "sets up the bundled gems in the #{app} WAR's init.rb" do
      warble_rb = File.expand_path("../../#{app}/config/warble.rb", __dir__)
      code = File.readlines(warble_rb).grep_v(/^\s*#/).join

      expect(code).to match(/init_contents << .*ASpaceGems\.setup/)
    end
  end
end
