require 'sequel'
require 'optparse'
Sequel.extension :migration
require 'db/migrations/143_migrate_agent_date_data_to_structured_dates'

# Restores agent dates that migration 143 skipped (GitHub #4458), using the
# date table of a database dump taken before the upgrade.
class RestoreAgentDates

  # Same order as migration 143 uses to choose the foreign key
  AGENT_COLUMNS = [:agent_person_id, :agent_family_id, :agent_corporate_entity_id, :agent_software_id,
                   :name_person_id, :name_family_id, :name_corporate_entity_id, :name_software_id,
                   :related_agents_rlshp_id].freeze

  RECORD_COLUMNS = [:accession_id, :deaccession_id, :archival_object_id, :resource_id, :event_id,
                    :digital_object_id, :digital_object_component_id].freeze

  COMPARED_COLUMNS = [:expression, :begin, :end].freeze

  AGENT_TABLES = [:agent_person, :agent_family, :agent_corporate_entity, :agent_software].freeze

  BATCH_SIZE = 1000

  Result = Struct.new(:date_id, :status, :reason)

  attr_reader :results

  # @param db [Sequel::Database] current database, holding the unlinked dates; written to
  # @param dump_dates [Sequel::Dataset] date table of the pre-upgrade dump; only read
  # @param dry_run [Boolean] roll back every change, report what would be restored
  def initialize(db, dump_dates, dry_run: false)
    @db = db
    @dump_dates = dump_dates
    @dry_run = dry_run
    @results = []
  end

  def run
    check_dump_columns

    each_orphan_batch do |orphans|
      dump_rows = @dump_dates.where(:id => orphans.map { |o| o[:id] })
                             .select(:id, *COMPARED_COLUMNS, *AGENT_COLUMNS)
                             .to_hash(:id)

      candidates = orphans.filter_map { |orphan| candidate(orphan, dump_rows[orphan[:id]]) }
      agent_groups(candidates).each { |group| restore_group(group) }
    end

    @results.sort_by!(&:date_id)
  end

  def summary
    @results.group_by(&:status).transform_values(&:length)
  end

  private

  def check_dump_columns
    missing = ([:id] + COMPARED_COLUMNS + AGENT_COLUMNS) - @dump_dates.columns
    raise ArgumentError, "The dump's date table has no #{missing.join(', ')} column(s). Is it from before the upgrade?" unless missing.empty?
  end

  def each_orphan_batch
    last_id = 0
    orphans = @db[:date].where(RECORD_COLUMNS.to_h { |column| [column, nil] })

    loop do
      batch = orphans.where { id > last_id }.order(:id).limit(BATCH_SIZE).all
      break if batch.empty?

      yield batch
      last_id = batch.last[:id]
    end
  end

  # Returns the orphan with its foreign key and agents to touch, or records why it is skipped
  def candidate(orphan, dump_row)
    return skip(orphan, 'not in dump') unless dump_row

    rel = AGENT_COLUMNS.find { |column| dump_row[column] }
    return skip(orphan, 'no agent link in dump') unless rel

    changed = COMPARED_COLUMNS.reject { |column| orphan[column] == dump_row[column] }
    return skip(orphan, "#{changed.join(', ')} differ from dump") unless changed.empty?

    owner_table = rel.to_s.delete_suffix('_id').to_sym
    owner_id = dump_row[rel]
    agents = agents_for(owner_table, owner_id)
    return skip(orphan, "#{owner_table} #{owner_id} no longer exists") if agents.empty?

    date = structured_date(orphan)
    return skip(orphan, "#{owner_table} #{owner_id} already has this date") if duplicate?(rel, owner_id, date)

    {:orphan => orphan, :rel => rel, :owner_id => owner_id, :agents => agents, :date => date}
  end

  def skip(orphan, reason)
    @results << Result.new(orphan[:id], 'skipped', reason)
    nil
  end

  def agents_for(owner_table, owner_id)
    row = @db[owner_table][:id => owner_id]
    return [] unless row

    if AGENT_TABLES.include?(owner_table)
      [[owner_table, owner_id]]
    elsif owner_table == :related_agents_rlshp
      AGENT_TABLES.flat_map { |table| [0, 1].map { |i| [table, row[:"#{table}_id_#{i}"]] } }.select(&:last)
    else
      agent_table = owner_table.to_s.sub('name_', 'agent_').to_sym
      [[agent_table, row[:"#{agent_table}_id"]]]
    end
  end

  # The rows migration 143 creates, with the string type column migration 148 introduced
  def structured_date(orphan)
    single = orphan[:date_type_id] == enum_value_id('date_type', 'single')
    label = {:date_label_id => orphan[:label_id],
             :date_type_structured => single ? 'single' : 'range',
             :date_certainty_id => orphan[:certainty_id],
             :date_era_id => orphan[:era_id],
             :date_calendar_id => orphan[:calendar_id]}

    if single
      # Same rule as migration 143: "-1950" = ended in 1950, no known start
      role = orphan[:expression]&.match?(/^\s?-\s?\d{4}$/) ? 'end' : 'begin'
      {:label => label, :table => :structured_date_single,
       :values => {:date_role_id => enum_value_id('date_role', role),
                   :date_standardized => orphan[:begin],
                   :date_expression => orphan[:expression]}}
    else
      expressions = begin
        process_date_expression(orphan[:expression].dup)
      rescue StandardError
        [orphan[:expression], nil]
      end
      {:label => label, :table => :structured_date_range,
       :values => {:begin_date_standardized => orphan[:begin],
                   :end_date_standardized => orphan[:end],
                   :begin_date_expression => expressions[0],
                   :end_date_expression => expressions[1]}}
    end
  end

  def duplicate?(rel, owner_id, date)
    values = date[:values].reject { |column, _| column == :date_role_id }

    # Compared in Ruby, MySQL collations ignore case and trailing spaces
    @db[:structured_date_label]
      .join(date[:table], :structured_date_label_id => :id)
      .where(Sequel.qualify(:structured_date_label, rel) => owner_id,
             :date_type_structured => date[:label][:date_type_structured])
      .select(*values.keys.map { |column| Sequel.qualify(date[:table], column) })
      .all
      .any? { |row| row == values }
  end

  def enum_value_id(enum_name, value)
    @enum_value_ids ||= {}
    @enum_value_ids[[enum_name, value]] ||= @db[:enumeration_value]
                                            .join(:enumeration, :id => :enumeration_id)
                                            .where(Sequel.qualify(:enumeration, :name) => enum_name, :value => value)
                                            .get(Sequel.qualify(:enumeration_value, :id))
  end

  # Candidates that share an agent end up in one group, so each agent is restored in one transaction
  def agent_groups(candidates)
    groups = {}

    candidates.each do |candidate|
      merged = candidate[:agents].map { |agent| groups[agent] }.compact.uniq
      group = merged.reduce([candidate]) { |all, other| all + other }
      group.flat_map { |c| c[:agents] }.each { |agent| groups[agent] = group }
    end

    groups.values.uniq(&:object_id)
  end

  def restore_group(group)
    @db.transaction(:rollback => (@dry_run ? :always : nil)) do
      group.each { |candidate| restore(candidate) }
      touch_agents(group.flat_map { |candidate| candidate[:agents] }.uniq)
    end

    group.each { |candidate| @results << Result.new(candidate[:orphan][:id], @dry_run ? 'would restore' : 'restored', "#{candidate[:rel]} #{candidate[:owner_id]}") }
  rescue StandardError => e
    group.each { |candidate| @results << Result.new(candidate[:orphan][:id], 'failed', "#{e.class}: #{e.message.lines.first&.strip} (agent rolled back)") }
  end

  def restore(candidate)
    now = Time.now
    timestamps = {:create_time => now, :system_mtime => now, :user_mtime => now}
    date = candidate[:date]

    label_id = @db[:structured_date_label].insert(date[:label].merge(timestamps, candidate[:rel] => candidate[:owner_id]))
    @db[date[:table]].insert(date[:values].merge(timestamps, :structured_date_label_id => label_id))
    @db[:date].where(:id => candidate[:orphan][:id]).delete
  end

  # New system_mtime gets the agent reindexed, new lock_version makes open edit forms conflict instead of dropping the date
  def touch_agents(agents)
    agents.each do |table, id|
      @db[table].where(:id => id).update(:system_mtime => Time.now, :lock_version => Sequel[:lock_version] + 1)
    end
  end


  def self.write_report(io, results)
    io.puts 'date_id,status,reason'
    results.sort_by(&:date_id).each { |r| io.puts [r.date_id, r.status, r.reason].map { |v| %("#{v.to_s.gsub('"', '""')}") }.join(',') }
  end

  def self.main(argv)
    options = {:dry_run => false}
    parser = OptionParser.new do |opts|
      opts.banner = "Usage: restore-agent-dates --dump-db-url JDBC_URL [--dry-run] [--report FILE]\n\n" \
                    "Restores agent dates that migration 143 left unlinked in the date table, using a restored\n" \
                    "copy of the database taken before the upgrade. Writes to the database in config.rb."
      opts.on('--dump-db-url URL', 'JDBC URL of the restored pre-upgrade database') { |url| options[:dump_db_url] = url }
      opts.on('--dry-run', 'Report what would be restored, write nothing') { options[:dry_run] = true }
      opts.on('--report FILE', 'Write the CSV report to FILE instead of standard output') { |file| options[:report] = file }
    end
    parser.parse!(argv.reject(&:empty?))
    abort(parser.help) if options[:dump_db_url].to_s.empty? || options[:dump_db_url].start_with?('${')

    # Opened first, so a bad path stops the run before any change; relative to the caller, the wrappers cd
    report_path = options[:report] && File.expand_path(options[:report], ENV['RESTORE_AGENT_DATES_CWD'] || Dir.pwd)
    begin
      report = report_path ? File.open(report_path, 'w') : $stdout
    rescue SystemCallError => e
      abort("Cannot write the report: #{e.message}")
    end

    if AppConfig[:db_url] =~ /jdbc:mysql/
      # Keeps its connector message out of the CSV report on stdout
      stdout, $stdout = $stdout, $stderr
      require 'db/sequel_mysql_timezone_workaround'
      $stdout = stdout
    end

    restorer = nil
    error = nil
    begin
      Sequel.connect(AppConfig[:db_url]) do |db|
        Sequel.connect(options[:dump_db_url]) do |dump_db|
          restorer = new(db, dump_db[:date], dry_run: options[:dry_run])
          restorer.run
        end
      end
    rescue StandardError => e
      error = e
    end

    write_report(report, restorer ? restorer.results : [])
    if report_path
      report.close
      $stderr.puts("Report: #{report_path}")
    end
    $stderr.puts("#{options[:dry_run] ? 'Dry run, nothing written. ' : ''}#{restorer&.summary&.map { |s, n| "#{s}: #{n}" }&.join(', ')}")
    abort("Stopped early, the dates above were processed: #{error.class}: #{error.message.lines.first&.strip}") if error
    exit(restorer.summary['failed'] ? 1 : 0)
  end
end

if File.expand_path($PROGRAM_NAME) == File.expand_path(__FILE__)
  # Config loading prints to stdout, which carries the CSV report
  stdout, $stdout = $stdout, $stderr
  ENV['ASPACE_LAUNCHER_BASE'] ? require_relative('../../launcher_init') : require('config/config-distribution')
  $stdout = stdout
  RestoreAgentDates.main(ARGV)
end
