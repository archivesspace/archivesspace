require 'spec_helper'
require_relative '../../launcher/restore_agent_dates/lib/restore_agent_dates'

describe 'Restoring agent dates skipped by migration 143', :disable_database_transaction do
  let(:dump_table) { :restore_agent_dates_dump }
  let(:agents) { [] }
  let(:date_ids) { [] }
  let(:person) { agent(create(:json_agent_person)) }

  around do |example|
    table = dump_table
    DB.open(false) do |db|
      db.create_table!(table) do
        Integer :id, :primary_key => true
        String :expression
        String :begin
        String :end
        RestoreAgentDates::AGENT_COLUMNS.each { |column| Integer column }
      end
    end
    example.run
  ensure
    DB.open(false) do |db|
      db.drop_table?(table)
      db[:date].where(:id => date_ids).delete
    end
    agents.reverse_each { |a| AgentPerson[a.id]&.delete }
  end

  def agent(json)
    agents << json
    json
  end

  def enum_id(db, enum_name, value)
    db[:enumeration_value]
      .join(:enumeration, :id => :enumeration_id)
      .where(Sequel.qualify(:enumeration, :name) => enum_name, :value => value)
      .get(Sequel.qualify(:enumeration_value, :id))
  end

  # A date row with no record link, like the ones migration 143 left behind; dump: nil leaves it out of the dump
  def orphan(expression, begin_date: '1900', end_date: nil, type: 'single', dump: {})
    DB.open(false) do |db|
      values = {:expression => expression, :begin => begin_date, :end => end_date}
      id = db[:date].insert(values.merge(:json_schema_version => 1,
                                         :label_id => enum_id(db, 'date_label', 'existence'),
                                         :date_type_id => enum_id(db, 'date_type', type),
                                         :certainty_id => enum_id(db, 'date_certainty', 'approximate'),
                                         :create_time => Time.now, :system_mtime => Time.now, :user_mtime => Time.now))
      date_ids << id
      db[dump_table].insert(values.merge(:id => id).merge(dump)) if dump
      id
    end
  end

  def restore(dry_run: false)
    DB.open(false) do |db|
      restorer = RestoreAgentDates.new(db, db[dump_table], dry_run: dry_run)
      restorer.run
      restorer
    end
  end

  def result(restorer, id)
    restorer.results.find { |r| r.date_id == id }&.to_a&.drop(1)
  end

  def single_dates(expression)
    DB.open(false) do |db|
      db[:structured_date_label].join(:structured_date_single, :structured_date_label_id => :id)
                                .where(:date_expression => expression).all
    end
  end

  def agent_row(json)
    DB.open(false) { |db| db[:agent_person][:id => json.id] }
  end

  def orphan_exists?(id)
    DB.open(false) { |db| db[:date].where(:id => id).any? }
  end

  it 'restores a single date the way migration 143 does, and touches the agent' do
    id = orphan('restore single', dump: {:agent_person_id => person.id, :name_person_id => 1})
    before = agent_row(person)

    restorer = restore

    expect(result(restorer, id)).to eq(['restored', "agent_person_id #{person.id}"])
    dates = single_dates('restore single')
    expect(dates.length).to eq(1)
    DB.open(false) do |db|
      expect(dates[0]).to include(:agent_person_id => person.id, :name_person_id => nil,
                                  :date_type_structured => 'single',
                                  :date_label_id => enum_id(db, 'date_label', 'existence'),
                                  :date_certainty_id => enum_id(db, 'date_certainty', 'approximate'),
                                  :date_role_id => enum_id(db, 'date_role', 'begin'),
                                  :date_standardized => '1900')
    end
    expect(orphan_exists?(id)).to be(false)
    expect(agent_row(person)[:lock_version]).to eq(before[:lock_version] + 1)
    expect(agent_row(person)[:system_mtime]).to be >= before[:system_mtime]
    expect(JSONModel(:agent_person).find(person.id).dates_of_existence.map { |d| d['structured_date_single']&.fetch('date_expression') }).to include('restore single')
  end

  it 'gives a single date with only an end year the end role' do
    orphan('-1950', begin_date: '1950', dump: {:agent_person_id => person.id})

    restore

    DB.open(false) { |db| expect(single_dates('-1950')[0][:date_role_id]).to eq(enum_id(db, 'date_role', 'end')) }
  end

  it 'restores other date types as ranges, splitting the expression' do
    id = orphan('1900-1950', end_date: '1950', type: 'inclusive', dump: {:agent_person_id => person.id})

    expect(result(restore, id)).to eq(['restored', "agent_person_id #{person.id}"])
    range = DB.open(false) do |db|
      db[:structured_date_label].join(:structured_date_range, :structured_date_label_id => :id)
                                .where(:agent_person_id => person.id, :begin_date_standardized => '1900').first
    end
    expect(range).to include(:date_type_structured => 'range', :begin_date_expression => '1900',
                             :end_date_expression => '1950', :end_date_standardized => '1950')
  end

  it 'links name dates to the name and relationship dates to the relationship, touching every agent involved' do
    other = agent(create(:json_agent_person))
    relationship = JSONModel(:agent_relationship_parentchild).new(:relator => 'is_child_of', :ref => other.uri)
    related = agent(create(:json_agent_person, 'related_agents' => [relationship.to_hash]))
    name_id, rlshp_id = DB.open(false) do |db|
      [db[:name_person].where(:agent_person_id => person.id).get(:id),
       db[:related_agents_rlshp].where(:agent_person_id_0 => [related.id, other.id]).get(:id)]
    end
    name_date = orphan('restore name', dump: {:name_person_id => name_id})
    rlshp_date = orphan('restore relationship', dump: {:related_agents_rlshp_id => rlshp_id})
    lock_versions = [person, other, related].map { |a| agent_row(a)[:lock_version] }

    restorer = restore

    expect(result(restorer, name_date)).to eq(['restored', "name_person_id #{name_id}"])
    expect(result(restorer, rlshp_date)).to eq(['restored', "related_agents_rlshp_id #{rlshp_id}"])
    expect(single_dates('restore name')[0]).to include(:name_person_id => name_id, :agent_person_id => nil)
    expect(single_dates('restore relationship')[0]).to include(:related_agents_rlshp_id => rlshp_id)
    expect([person, other, related].map { |a| agent_row(a)[:lock_version] }).to eq(lock_versions.map { |v| v + 1 })
  end

  it 'skips dates it cannot match safely' do
    missing_agent_id = DB.open(false) { |db| db[:agent_person].max(:id) + 1000 }
    not_in_dump = orphan('restore not in dump', dump: nil)
    no_link = orphan('restore no link')
    changed = orphan('restore changed', dump: {:agent_person_id => person.id, :begin => '1901'})
    deleted = orphan('restore deleted', dump: {:agent_person_id => missing_agent_id})

    restorer = restore

    expect(result(restorer, not_in_dump)).to eq(['skipped', 'not in dump'])
    expect(result(restorer, no_link)).to eq(['skipped', 'no agent link in dump'])
    expect(result(restorer, changed)).to eq(['skipped', 'begin differ from dump'])
    expect(result(restorer, deleted)).to eq(['skipped', "agent_person #{missing_agent_id} no longer exists"])
    expect([not_in_dump, no_link, changed, deleted].map { |id| orphan_exists?(id) }).to all(be(true))
  end

  it 'skips dates the agent already has and finds nothing to do on a second run' do
    first = orphan('restore twice', dump: {:agent_person_id => person.id})
    restore
    second = orphan('restore twice', dump: {:agent_person_id => person.id})

    restorer = restore

    expect(result(restorer, first)).to be_nil
    expect(result(restorer, second)).to eq(['skipped', "agent_person #{person.id} already has this date"])
    expect(single_dates('restore twice').length).to eq(1)
  end

  it 'writes nothing in a dry run' do
    id = orphan('restore dry run', dump: {:agent_person_id => person.id})
    before = agent_row(person)

    restorer = restore(dry_run: true)

    expect(result(restorer, id)).to eq(['would restore', "agent_person_id #{person.id}"])
    expect(single_dates('restore dry run')).to be_empty
    expect(orphan_exists?(id)).to be(true)
    expect(agent_row(person)[:lock_version]).to eq(before[:lock_version])
  end

  it 'rolls back every date of the agents involved when one fails' do
    other = agent(create(:json_agent_person))
    relationship = JSONModel(:agent_relationship_parentchild).new(:relator => 'is_child_of', :ref => other.uri)
    related = agent(create(:json_agent_person, 'related_agents' => [relationship.to_hash]))
    rlshp_id = DB.open(false) { |db| db[:related_agents_rlshp].where(:agent_person_id_0 => [related.id, other.id]).get(:id) }
    rlshp_date = orphan('restore rolled back', dump: {:related_agents_rlshp_id => rlshp_id})
    failing = orphan('restore failing', dump: {:agent_person_id => other.id})
    unrelated = orphan('restore unrelated', dump: {:agent_person_id => person.id})
    allow_any_instance_of(RestoreAgentDates).to receive(:restore).and_wrap_original do |method, candidate|
      raise Sequel::DatabaseError, 'insert failed' if candidate[:orphan][:id] == failing

      method.call(candidate)
    end

    restorer = restore

    expect(result(restorer, failing)).to eq(['failed', 'Sequel::DatabaseError: insert failed (agent rolled back)'])
    expect(result(restorer, rlshp_date)).to eq(['failed', 'Sequel::DatabaseError: insert failed (agent rolled back)'])
    expect(result(restorer, unrelated)[0]).to eq('restored')
    expect(single_dates('restore rolled back')).to be_empty
    expect(orphan_exists?(rlshp_date)).to be(true)
    expect(restorer.summary).to include('failed' => 2, 'restored' => 1)
  end

  it 'refuses a dump without the agent columns' do
    DB.open(false) do |db|
      expect { RestoreAgentDates.new(db, db[:date]).run }.to raise_error(ArgumentError, /agent_person_id/)
    end
  end

  it 'writes the report as CSV sorted by date id' do
    report = StringIO.new
    RestoreAgentDates.write_report(report, [RestoreAgentDates::Result.new(12, 'skipped', 'expression "x" differs'),
                                            RestoreAgentDates::Result.new(3, 'restored', 'agent_person_id 1')])

    expect(report.string).to eq(<<~CSV)
      date_id,status,reason
      "3","restored","agent_person_id 1"
      "12","skipped","expression ""x"" differs"
    CSV
  end
end
