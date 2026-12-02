# frozen_string_literal: true

require 'json'
require 'rspec/core/formatters/base_formatter'

# Wall time per spec file (top-level groups, before(:all) hooks included) as JSON, read by spec_shards.rb record
class FileDurationsFormatter < RSpec::Core::Formatters::BaseFormatter
  RSpec::Core::Formatters.register self, :example_group_started, :example_group_finished, :close

  def initialize(output)
    super
    @durations = Hash.new(0.0)
    @started = {}
  end

  def example_group_started(notification)
    group = notification.group
    @started[group] = monotonic_now if group.top_level?
  end

  def example_group_finished(notification)
    group = notification.group
    return unless @started.key?(group)

    @durations[group.metadata[:file_path].delete_prefix('./')] += monotonic_now - @started.delete(group)
  end

  def close(_notification)
    output.puts JSON.pretty_generate(@durations.sort.to_h { |path, seconds| [path, seconds.round(1)] })
  end

  private

  def monotonic_now
    Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end
