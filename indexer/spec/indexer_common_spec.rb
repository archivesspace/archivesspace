require 'spec_helper'
require_relative '../app/lib/indexer_common'

describe "indexer common" do
  let (:indexer) { IndexerCommon.new(AppConfig[:backend_url]) }

  let (:resource) {
    resource = create(:json_resource,
                      publish: true,
                      instances: [],
                      notes: [
                        build(:json_note_multipart,
                              subnotes: [
                                build(:json_note_text, publish: true, content: "had 5 wives"),
                                build(:json_note_text, publish: false, content: "..and 12 mistresses")
                              ])
                      ])
    resolved = IndexerCommonConfig.resolved_attributes
    resource = JSONModel(:resource).find(resource.id, 'resolve[]' => resolved)
    resource
  }

  let(:container_profile) {
    create(:json_container_profile, notes: "Unlike other record types, my notes property is a String")
  }

  describe "Mapping JSONModel(:type) records to documents for Solr" do

    it "creates published-only versions of 'fullrecord' and 'notes' index fields" do
      allow(IndexBatch).to receive(:new) { [] }

      allow(indexer).to receive(:index_batch) do |batch, timing = IndexerTiming.new, opts = {}|
        fullrecord = batch.first['fullrecord'].join(' ')
        expect(fullrecord).not_to include("5 wives")
        expect(fullrecord).to include("12 mistresses")

        fullrecord_published = batch.first['fullrecord_published'].join(' ')
        expect(fullrecord_published).to include("5 wives")
        expect(fullrecord_published).not_to include("12 mistresses")

        notes = batch.first['notes'].join(' ')
        expect(notes).not_to include("5 wives")
        expect(notes).to include("12 mistresses")

        notes_published = batch.first['notes_published'].join(' ')
        expect(notes_published).to include("5 wives")
        expect(notes_published).not_to include("12 mistresses")
      end

      records = [
        {
          'uri' => resource.uri,
          'record' => resource.to_hash(:trusted)
        }
      ]

      indexer.index_records(records)
    end

  end

  it "can deal with schema that have a 'notes' property that takes strings" do
    allow(IndexBatch).to receive(:new) { [] }

    allow(indexer).to receive(:index_batch) do |batch, timing = IndexerTiming.new, opts = {}|
      fullrecord = (batch.first['fullrecord_published'] + batch.first['fullrecord']).join(' ')
      expect(fullrecord).to include(container_profile.notes)
    end

    records = [
      {
        'uri' => container_profile.uri,
        'record' => container_profile.to_hash(:trusted)
      }
    ]

    indexer.index_records(records)
  end

  describe "agent_contacts" do
    def contact(email)
      {'jsonmodel_type' => 'agent_contact', 'name' => 'Contact', 'email' => email}
    end

    def agent(type, email)
      {'jsonmodel_type' => type, 'publish' => true, 'title' => 'Agent',
       'display_name' => {'sort_name' => 'Agent'}, 'agent_contacts' => [contact(email)]}
    end

    def repository_json
      {
        'jsonmodel_type' => 'repository',
        'repo_code' => 'TEST',
        'agent_representation' => {
          'ref' => '/agents/corporate_entities/1',
          '_resolved' => {
            'jsonmodel_type' => 'agent_corporate_entity',
            'agent_contacts' => [contact('repository@example.com')]
          }
        }
      }
    end

    let(:record) {
      build(:json_resource, title: 'Resource with agents', publish: true, instances: []).to_hash(:raw).merge(
        'uri' => '/repositories/2/resources/1',
        'linked_agents' => [
          {'role' => 'creator', 'ref' => '/agents/people/1',
           '_resolved' => agent('agent_person', 'person@example.com')}
        ],
        'ancestors' => [
          {'ref' => '/repositories/2/resources/2',
           '_resolved' => {'linked_agents' => [
             {'role' => 'creator', 'ref' => '/agents/families/1',
              '_resolved' => agent('agent_family', 'family@example.com')}
           ]}}
        ],
        'repository' => {'ref' => '/repositories/2', '_resolved' => repository_json}
      )
    }

    it "are empty in resolved agents" do
      json = ASUtils.to_json(indexer.sanitize_json(record))

      expect(json).to include('Resource with agents')
      expect(json).not_to include('person@example.com')
      expect(json).not_to include('family@example.com')
    end

    it "are kept in a repository's agent_representation" do
      expect(ASUtils.to_json(indexer.sanitize_json(record))).to include('repository@example.com')
      expect(ASUtils.to_json(indexer.sanitize_json(repository_json))).to include('repository@example.com')
    end

    it "are empty in an agent" do
      expect(indexer.sanitize_json(agent('agent_person', 'person@example.com'))['agent_contacts']).to eq([])
    end

    it "are not in the json and fullrecord fields of resolved agents" do
      allow(IndexBatch).to receive(:new) { [] }

      allow(indexer).to receive(:index_batch) do |batch, timing = IndexerTiming.new, opts = {}|
        doc = batch.first
        text = [doc['json'], *doc['fullrecord_published'], *doc['fullrecord']].join(' ')

        expect(text).to include('Resource with agents')
        expect(text).not_to include('person@example.com')
        expect(text).not_to include('family@example.com')
      end

      indexer.index_records([{'uri' => record['uri'], 'record' => record}])
    end
  end

end
