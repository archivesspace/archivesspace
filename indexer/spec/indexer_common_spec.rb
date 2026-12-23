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

  describe "do_http_request" do
    it "uses the Solr timeout to send a request and to wait for the response" do
      timeout = AppConfig[:indexer_solr_timeout_seconds].to_i
      expect(ASHTTP).to receive(:start_uri).with(anything, {:read_timeout => timeout, :write_timeout => timeout})

      indexer.do_http_request(indexer.solr_url, Net::HTTP::Post.new('/update'))
    end

    it "returns a 408 response when a request cannot be sent in time" do
      allow(ASHTTP).to receive(:start_uri).and_raise(Net::WriteTimeout)

      response = indexer.do_http_request(indexer.solr_url, Net::HTTP::Post.new('/update'))
      expect(response.code).to eq('408')
    end
  end

  describe "index_records when Solr does not accept a batch" do
    let(:records) do
      (1..3).map do |id|
        uri = "/repositories/2/accessions/#{id}"
        record = build(:json_accession,
                       'uri' => uri,
                       'repository' => {'ref' => '/repositories/2', '_resolved' => {'repo_code' => 'repo'}},
                       'instances' => [])
        {'uri' => uri, 'record' => record.to_hash(:raw).merge('display_string' => "Accession #{id}")}
      end
    end
    let(:indexed) { [] }

    # Answers with the code that the block returns for the URIs in the update
    def solr_answers
      allow(indexer).to receive(:do_http_request) do |_url, request|
        uris = request.body_stream ? JSON.parse(request.body_stream.read).map {|doc| doc['uri']} : []
        code = yield(uris)
        indexed.concat(uris) if code == '200'
        double('response', code: code, body: 'the Solr response')
      end
    end

    before do
      allow(Log).to receive(:error)
    end

    it "indexes the other records of a batch that has a record Solr rejects" do
      solr_answers {|uris| uris.include?(records[1]['uri']) ? '400' : '200'}
      expect(Log).to receive(:error).with(/rejected #{records[1]['uri']}\b/).once

      expect(indexer.index_records(records)).to be(true)
      expect(indexed).to eq([records[0]['uri'], records[2]['uri']])
    end

    it "stops and returns false when Solr fails while the records are sent one by one" do
      solr_answers {|uris| uris.length > 1 ? '400' : (uris == [records[1]['uri']] ? '408' : '200')}

      expect(indexer.index_records(records)).to be(false)
      expect(indexed).to eq([records[0]['uri']])
    end

    %w(404 408 429 500 503).each do |code|
      it "returns false and does not send the records one by one for a #{code}" do
        solr_answers { code }
        expect(indexer).to receive(:do_http_request).once

        expect(indexer.index_records(records)).to be(false)
      end
    end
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
