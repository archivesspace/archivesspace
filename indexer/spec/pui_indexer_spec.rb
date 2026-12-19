require 'spec_helper'
require_relative '../app/lib/pui_indexer'

describe "PUI indexer" do
  let (:indexer) do
    indexer = PUIIndexer.new(AppConfig[:backend_url], nil, 'PUIIndexer')

    def indexer.prepare_docs(records)
      records.map {|rec|
        rec_hash = rec.to_hash(:raw)
        rec_hash['display_string'] = rec_hash['title']

        {'record' => rec_hash, 'uri' => rec['uri']}
      }
    end

    # We run the first portion of the index here so that we can separate out the 
    # initial doc rules and the final doc rules.
    # This is ugly because we are copy/pasting from IndexerCommon index_records
    # with no way to know if that method changes.
    def indexer.start_index(record)

      # c/p start
      values = record['record']
      uri = record['uri']

      reference = JSONModel.parse_reference(uri)
      record_type = reference && reference[:type]

      doc = {}

      doc['id'] = uri
      doc['uri'] = uri
      doc['title'] = values['title']
      doc['primary_type'] = record_type
      doc['types'] = [record_type]
      doc['json'] = ASUtils.to_json(sanitize_json(values))
      doc['suppressed'] = values.has_key?('suppressed') && values['suppressed']
      if doc['suppressed']
        doc['publish'] = false
      elsif is_repository_unpublished?(uri, values)
        doc['publish'] = false
      elsif values['has_unpublished_ancestor']
        doc['publish'] = false
      else
        doc['publish'] = values.has_key?('publish') && values['publish']
      end
      doc['system_generated'] = values.has_key?('system_generated') ? values['system_generated'].to_s : 'false'
      doc['repository'] = get_record_scope(uri)
      # c/p end

      doc
    end

    def indexer.run_all_but_final_doc_rules(doc, rec)
      @document_prepare_hooks.each_with_index do |hook, idx|
        unless idx == @document_prepare_hooks.count - 1
          hook.call(doc, rec)
        end
      end
    end

    def indexer.run_final_doc_rules(doc, rec)
      @document_prepare_hooks.last.call(doc, rec)
    end

    indexer
  end
  describe "initialize" do
    it "initializes appropriately" do
    #    def initialize(backend = nil, state = nil, name)
    end
  end
  describe "fetch_records" do
    it "fetches records" do
    #    def fetch_records(type, ids, resolve)
    end
  end
  describe "get_indexer" do
    it "gets an indexer" do
    #    def self.get_indexer(state = nil, name = "PUI Indexer")
    end
  end
  describe "resolved_attributes" do
    it "returns resolved attributes" do
    #   def resolved_attributes
    end
  end
  describe "record_types" do
    it "returns record types" do
    #    def record_types
    end
  end
  describe "configure_doc_rules" do
    it "configures document rules" do
    #    def configure_doc_rules
    end
  end
  describe "add_infscroll_docs" do
    it "adds infscroll docs" do
    #    def add_infscroll_docs(resource_uris, batch)
    end
  end
  describe "skip_index_record?" do
    it "determines if it should skip index record" do
    # def skip_index_record?(record)
    end
  end
  describe "skip_index_doc?" do
    it "determines if it should skip index doc" do
      # def skip_index_doc?(doc)
    end
  end
  describe "index_round_complete" do
    let(:repository) { double('repository', id: JSONModel.repository, repo_code: 'repo') }
    let(:root_uri) { JSONModel(:resource).uri_for(1) }
    let(:state) { indexer.instance_variable_get(:@state) }

    before do
      allow(state).to receive(:get_last_mtime).and_return(0)
      allow(JSONModel::HTTP).to receive(:get_json) { |uri, _params| uri == JSONModel(:resource).uri_for ? [1] : [] }
      allow(indexer).to receive(:publicly_visible_roots).and_return([])
      allow(indexer).to receive(:send_commit)
      allow(indexer).to receive(:handle_deletes)
      allow(indexer).to receive(:delete_records)
    end

    it "deletes the tree documents of roots that are not published" do
      expect(indexer).to receive(:do_http_request) do |_url, request|
        expect(JSON.parse(request.body)['delete']).to eq([{'query' => "{!prefix f=id}#{root_uri}/"}])
        double('response', code: '200')
      end
      expect(state).to receive(:set_last_mtime).exactly(6).times

      indexer.index_round_complete(repository)
    end

    it "keeps the tree state when the tree documents cannot be deleted" do
      allow(indexer).to receive(:do_http_request).and_return(double('response', code: '500', body: 'error'))
      expect(state).not_to receive(:set_last_mtime)

      indexer.index_round_complete(repository)
    end
  end
  describe "run_index_round" do
    let(:state) { indexer.instance_variable_get(:@state) }
    let(:repository) do
      record = {'uri' => '/repositories/2', 'repo_code' => 'repo', 'publish' => false}
      double('repository', id: 2, uri: record['uri'], publish: false, to_hash: record).tap do |repository|
        allow(repository).to receive(:[]).with('system_mtime').and_return(Time.now.utc.iso8601)
      end
    end

    before do
      allow(indexer).to receive(:login)
      allow(JSONModel(:repository)).to receive(:all).and_return([repository])
      allow(state).to receive(:get_last_mtime).and_return(0)
      allow(indexer).to receive(:index_records)
      allow(indexer).to receive(:send_commit)
      allow(indexer).to receive(:handle_deletes)
    end

    it "advances the repositories state when the documents of an unpublished repository are deleted" do
      allow(indexer).to receive(:do_http_request).and_return(double('response', code: '200'))
      expect(state).to receive(:set_last_mtime).with('repositories', 'repositories', anything)

      indexer.run_index_round
    end

    it "keeps the repositories state when the documents of an unpublished repository cannot be deleted" do
      allow(indexer).to receive(:do_http_request).and_return(double('response', code: '500', body: 'error'))
      expect(state).not_to receive(:set_last_mtime).with('repositories', 'repositories', anything)

      indexer.run_index_round
    end
  end
  describe "stage_unpublished_for_deletion" do
    it "stages unpublished records for deletion" do
      # def stage_unpublished_for_deletion(doc_id)
    end
  end

  describe "final_doc_rules" do
    it "runs final PUI doc rules and removes ancestor data after all other hooks have run" do
      res = build(:json_resource,
                 'uri' => '/repositories/2/resources/1',
                 'title' => "Resource",
                 'repository' => {
                   'ref' => '/repositories/2',
                   '_resolved' => {
                     'repo_code' => 'woop',
                   },
                 },
                 'publish' => true,
                 'instances' => [])

      ao = build(:json_archival_object,
                 'uri' => '/repositories/2/archival_objects/123',
                 'title' => "AO with ancestor",
                 'repository' => {
                   'ref' => '/repositories/2',
                   '_resolved' => {
                     'repo_code' => 'woop',
                   },
                 },
                 'publish' => true,
                 'has_unpublished_ancestor' => false,
                 'instances' => [],
                 'ancestors' => [{
                    "ref" => "/repositories/2/resources/1",
                    "_resolved" => res
                  }],
                 'resource' => "/repositories/2/resources/1")

      rec = indexer.prepare_docs([ao]).first
      doc = indexer.start_index(rec)

      indexer.run_all_but_final_doc_rules(doc, rec)
      expect(rec['record']['ancestors'].count).to be(1)

      indexer.run_final_doc_rules(doc, rec)
      expect(rec['record']['ancestors']).to be_nil

    end
  end

  describe "index_records when Solr rejects a batch" do
    it "sends the same documents one by one, with their ancestor data" do
      resource = build(:json_resource,
                       'uri' => '/repositories/2/resources/1',
                       'publish' => true,
                       'instances' => []).to_hash(:raw)

      archival_objects = [1, 2].map do |id|
        build(:json_archival_object,
              'uri' => "/repositories/2/archival_objects/#{id}",
              'repository' => {'ref' => '/repositories/2', '_resolved' => {'repo_code' => 'woop'}},
              'publish' => true,
              'has_unpublished_ancestor' => false,
              'instances' => [],
              'ancestors' => [{'ref' => '/repositories/2/resources/1', 'level' => 'collection', '_resolved' => resource}],
              'resource' => {'ref' => '/repositories/2/resources/1'})
      end

      updates = []
      allow(Log).to receive(:error)
      allow(indexer).to receive(:do_http_request) do |_url, request|
        updates << JSON.parse(request.body_stream.read) if request.body_stream
        double('response', code: updates.length == 1 ? '400' : '200', body: 'the Solr response')
      end

      expect(indexer.index_records(indexer.prepare_docs(archival_objects))).to be(true)

      batch, *single_updates = updates
      expect(batch.map {|doc| doc['ancestors']}).to eq([['/repositories/2/resources/1']] * 2)
      expect(single_updates).to eq(batch.map {|doc| [doc]})
    end
  end
end
