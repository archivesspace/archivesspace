require 'spec_helper'

describe 'Migration 143: agent dates to structured dates', :disable_database_transaction do
  let(:migration) {
    migration_file = File.join(File.dirname(__FILE__), '../../common/db/migrations/143_migrate_agent_date_data_to_structured_dates.rb')
    eval(File.read(migration_file), TOPLEVEL_BINDING, migration_file)
  }

  let(:agent_columns) {
    {
      :agent_person_id => :agent_person,
      :agent_family_id => :agent_family,
      :agent_corporate_entity_id => :agent_corporate_entity,
      :agent_software_id => :agent_software,
      :name_person_id => :name_person,
      :name_family_id => :name_family,
      :name_corporate_entity_id => :name_corporate_entity,
      :name_software_id => :name_software,
      :related_agents_rlshp_id => :related_agents_rlshp
    }
  }

  let(:agent) { create(:json_agent_person) }
  let(:name_id) { DB.open { |db| db[:name_person].filter(:agent_person_id => agent.id).get(:id) } }
  let(:agent_date_ids) { [] }
  let(:agent_expressions) { Hash.new { |hash, kind| hash[kind] = [] } }
  let(:other_date_ids) { [] }

  # The migration drops the agent columns from date and migration 148 drops date_type_structured_id, so add them back
  around do |example|
    columns = agent_columns
    DB.open do |db|
      db.alter_table(:date) do
        columns.each { |column, table| add_foreign_key(column, table, :null => true) }
      end
      db.alter_table(:structured_date_label) { add_column(:date_type_structured_id, Integer, :null => true) }
    end
    example.run
  ensure
    AgentPerson[agent.id]&.delete
    DB.open do |db|
      remaining = columns.keys & db.schema(:date, :reload => true).map(&:first)
      db.alter_table(:date) { remaining.each { |column| drop_foreign_key(column) } } unless remaining.empty?
      db[:date].filter(:id => agent_date_ids + other_date_ids).delete
      db.alter_table(:structured_date_label) { drop_column(:date_type_structured_id) }
    end
  end

  # Every third row has no agent, like the dates of other record types the migration skips
  def create_dates(count)
    kinds = [:agent_single, :agent_range, nil, :name_single, :agent_single, nil]

    DB.open do |db|
      label_id = enum_value_id(db, 'date_label', 'existence')
      single_id = enum_value_id(db, 'date_type', 'single')
      inclusive_id = enum_value_id(db, 'date_type', 'inclusive')

      count.times do |i|
        kind = kinds[i % kinds.length]
        id = db[:date].insert(:json_schema_version => 1,
                              :label_id => label_id,
                              :date_type_id => ((kind == :agent_range) ? inclusive_id : single_id),
                              :expression => "migration 143 #{i}",
                              :begin => '1900',
                              :agent_person_id => (agent.id if [:agent_single, :agent_range].include?(kind)),
                              :name_person_id => (name_id if kind == :name_single),
                              :create_time => Time.now,
                              :system_mtime => Time.now,
                              :user_mtime => Time.now)
        if kind
          agent_date_ids << id
          agent_expressions[kind] << "migration 143 #{i}"
        else
          other_date_ids << id
        end
      end
    end
  end

  def enum_value_id(db, enum_name, value)
    db[:enumeration_value]
      .join(:enumeration, :id => :enumeration_id)
      .filter(Sequel.qualify(:enumeration, :name) => enum_name, :value => value)
      .get(Sequel.qualify(:enumeration_value, :id))
  end

  def migrated_expressions(table, expression_column, owner_column, owner_id)
    DB.open do |db|
      db[table]
        .join(:structured_date_label, :id => :structured_date_label_id)
        .filter(Sequel.qualify(:structured_date_label, owner_column) => owner_id)
        .filter(Sequel.like(expression_column, 'migration 143 %'))
        .select_map(expression_column)
    end
  end

  it 'migrates every agent date when the date table spans several pages' do
    create_dates(3000)
    single_id = DB.open { |db| enum_value_id(db, 'date_type', 'single') }

    expect {
      DB.open { |db| migration.apply(db, :up) }
    }.to output(/^date_type_id\s+: #{single_id}$/).to_stderr

    expect(migrated_expressions(:structured_date_single, :date_expression, :agent_person_id, agent.id)).to match_array(agent_expressions[:agent_single])
    expect(migrated_expressions(:structured_date_range, :begin_date_expression, :agent_person_id, agent.id)).to match_array(agent_expressions[:agent_range])
    expect(migrated_expressions(:structured_date_single, :date_expression, :name_person_id, name_id)).to match_array(agent_expressions[:name_single])
    expect(DB.open { |db| db[:date].filter(:id => agent_date_ids).count }).to eq(0)
    expect(DB.open { |db| db[:date].filter(:id => other_date_ids).count }).to eq(other_date_ids.length)
  end
end
