# frozen_string_literal: true

require 'json'

# Splits the feature specs of an application (frontend or public) across CI shards so that every
# shard takes about as long, by the per-file durations recorded from earlier runs.
#
#   ruby build/scripts/spec_shards.rb files frontend 8 3
#     the rspec -P pattern (comma separated files) of shard 3 of 8
#   ruby build/scripts/spec_shards.rb record frontend durations-1.json durations-2.json ...
#     rewrites frontend/spec/feature_durations.json from the FileDurationsFormatter reports of full runs,
#     e.g. the CI artifacts of green runs: gh run download <run id> -p 'feature_durations(frontend-features-*' -D tmp/durations
module SpecShards
  ROOT = File.expand_path('../..', __dir__)
  FEATURE_GLOB = 'spec/features/**/*_spec.rb'
  EXAMPLE_LINE = /^\s*(it|scenario|specify|example|it_behaves_like|include_examples)\b/

  module_function

  def app_dir(app)
    raise ArgumentError, "unknown application #{app}" unless %w[frontend public].include?(app)

    File.join(ROOT, app)
  end

  def durations_file(app)
    File.join(app_dir(app), 'spec', 'feature_durations.json')
  end

  def feature_paths(app)
    Dir.glob(FEATURE_GLOB, base: app_dir(app)).sort
  end

  # Longest file first onto the least loaded shard
  def shard(app, total, index, durations = load_durations(app))
    raise ArgumentError, "shard #{index} is not in 1..#{total}" unless (1..total).cover?(index)

    paths = feature_paths(app)
    average = average_example_seconds(app, durations.slice(*paths))
    # a file without a recorded duration is estimated from its example count
    seconds = paths.to_h { |path| [path, durations.fetch(path) { example_count(app, path) * average }] }

    shards = Array.new(total) { [] }
    loads = Array.new(total, 0)
    paths.sort_by { |path| [-seconds[path], path] }.each do |path|
      lightest = loads.index(loads.min)
      shards[lightest] << path
      loads[lightest] += seconds[path]
    end

    shards.fetch(index - 1).sort
  end

  def average_example_seconds(app, durations)
    examples = durations.keys.sum { |path| example_count(app, path) }
    return 10 if examples.zero?

    durations.values.sum / examples.to_f
  end

  def example_count(app, path)
    [File.foreach(File.join(app_dir(app), path)).count { |line| line.match?(EXAMPLE_LINE) }, 1].max
  end

  def load_durations(app)
    file = durations_file(app)
    File.exist?(file) ? JSON.parse(File.read(file)) : {}
  end

  # a file reported by several runs gets its average duration
  def record_durations(app, report_paths)
    totals = Hash.new(0.0)
    runs = Hash.new(0)

    report_paths.each do |report_path|
      JSON.parse(File.read(report_path)).each do |path, seconds|
        runs[path] += 1
        totals[path] += seconds
      end
    end

    durations = totals.sort.to_h { |path, total| [path, (total / runs[path]).round] }
    File.write(durations_file(app), "#{JSON.pretty_generate(durations)}\n")
  end
end

if $PROGRAM_NAME == __FILE__
  command, app, *args = ARGV
  case command
  when 'files'
    puts SpecShards.shard(app, Integer(args[0]), Integer(args[1])).join(',')
  when 'record'
    SpecShards.record_durations(app, args)
  else
    abort "usage: #{$PROGRAM_NAME} files <frontend|public> <total> <index> | record <frontend|public> <report.json>..."
  end
end
