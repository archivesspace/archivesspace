require 'spec_helper'
require_relative '../app/lib/periodic_indexer'

describe "periodic indexer" do

  let (:indexer) do
    indexer = PeriodicIndexer.new

    def indexer.index_batch(batch, timing)
      @index_batch = batch
    end

    def indexer.prepare_docs(records)
      prepared_records = records.map {|rec|
        rec_hash = rec.to_hash(:raw)
        rec_hash['display_string'] = rec_hash['title']

        {'record' => rec_hash, 'uri' => rec['uri']}}

      index_records(prepared_records)
    end

    def indexer.records
      result = []

      @index_batch.each do |rec|
        result << rec
      end

      result
    end

    indexer
  end

  describe "initialize" do
    it "initializes the indexer" do
      # def initialize(backend_url = nil, state = nil, indexer_name = nil)
    end
  end
  describe "start_worker_thread" do
    it "starts a worker thread" do
      # def start_worker_thread(queue, record_type)
    end
  end
  describe "run_index_round" do
    it "runs and index round" do
      # def run_index_round
    end

    context "when Solr answers an update" do
      let(:state) { double('state', get_last_mtime: 0) }
      let(:indexer) { PeriodicIndexer.new(nil, state) }
      let(:repository_mtime) { Time.at(0) }
      let(:repository) do
        record = {'uri' => '/repositories/2', 'repo_code' => 'repo', 'publish' => true}
        double('repository', id: 2, uri: record['uri'], repo_code: 'repo', publish: true, to_hash: record).tap do |repository|
          allow(repository).to receive(:[]).with('system_mtime').and_return(repository_mtime.utc.iso8601)
        end
      end
      let(:accession) do
        build(:json_accession,
              'uri' => '/repositories/2/accessions/1',
              'repository' => {'ref' => '/repositories/2', '_resolved' => {'repo_code' => 'repo'}},
              'instances' => [])
      end

      before do
        allow(state).to receive(:get_last_mtime).with('repositories', 'repositories').and_return(Time.now.to_i)
        allow(state).to receive(:set_last_mtime)
        allow(indexer).to receive(:login)
        allow(indexer).to receive(:record_types).and_return([:accession])
        allow(indexer).to receive(:fetch_records).and_return([accession])
        allow(indexer).to receive(:handle_deletes)
        allow(JSONModel(:repository)).to receive(:all).and_return([repository])
        allow(JSONModel).to receive(:set_repository)
        allow(JSONModel::HTTP).to receive(:get_json).and_return([1])
        allow(Log).to receive(:error)
      end

      def solr_answers(code)
        allow(indexer).to receive(:do_http_request).and_return(double('response', code: code, body: 'the Solr response'))
      end

      it "advances the state of the record type when the batch is indexed" do
        solr_answers('200')
        expect(state).to receive(:set_last_mtime).with(2, :accession, anything)

        indexer.run_index_round
      end

      it "keeps the state of the record type and logs the records when the batch fails" do
        solr_answers('408')
        expect(state).not_to receive(:set_last_mtime).with(2, :accession, anything)
        expect(Log).to receive(:error).with(%r{/repositories/2/accessions/1})

        indexer.run_index_round
      end

      it "advances the state of the record type when Solr rejects a record" do
        solr_answers('400')
        expect(state).to receive(:set_last_mtime).with(2, :accession, anything)

        indexer.run_index_round
      end

      context "when a record cannot be converted" do
        let(:accessions) do
          (1..3).map do |id|
            build(:json_accession,
                  'uri' => "/repositories/2/accessions/#{id}",
                  'repository' => {'ref' => '/repositories/2', '_resolved' => {'repo_code' => 'repo'}},
                  'instances' => [])
          end
        end
        let(:sent) { [] }

        before do
          allow(indexer).to receive(:fetch_records).and_return(accessions)
          allow(Log).to receive(:exception)
          indexer.add_document_prepare_hook {|doc, _record| raise 'bad record' if doc['uri'] == accessions[0].uri }
        end

        def solr_answers(code)
          allow(indexer).to receive(:do_http_request) do |_url, request|
            sent.concat(JSON.parse(request.body_stream.read).map {|doc| doc['uri']}) if request.body_stream
            double('response', code: code, body: 'the Solr response')
          end
        end

        it "indexes the other records one by one" do
          solr_answers('200')
          indexer.run_index_round

          expect(sent).to eq([accessions[1].uri, accessions[2].uri])
        end

        it "stops at the first record that Solr does not index in time" do
          solr_answers('408')
          expect(state).not_to receive(:set_last_mtime).with(2, :accession, anything)
          indexer.run_index_round

          expect(sent).to eq([accessions[1].uri])
        end
      end

      context "with an updated repository" do
        let(:repository_mtime) { Time.now + 60 }

        it "advances the repositories state when the repository is indexed" do
          solr_answers('200')
          expect(state).to receive(:set_last_mtime).with('repositories', 'repositories', anything)

          indexer.run_index_round
        end

        it "keeps the repositories state when the repository is not indexed" do
          solr_answers('408')
          expect(state).not_to receive(:set_last_mtime).with('repositories', 'repositories', anything)

          indexer.run_index_round
        end
      end
    end
  end
  describe "index_round_complete" do
    it "determines if the index round is complete" do
    # def index_round_complete(repository)
    end
  end
  describe "handle_deletes" do
    it "handles deletes" do
      # def handle_deletes(opts = {})
    end
  end
  describe "run" do
    it "runs the indexer" do
      # def run
    end
  end
  describe "log" do
    it "logs stuff" do
    # def log(line)
    end
  end
  describe "get_indexer" do
    it "gets the indexer" do
      # def self.get_indexer(state = nil, name = "Staff Indexer")
    end
  end
  describe "fetch_records" do
    it "fetches records" do
      # def fetch_records(type, ids, resolve)
    end
  end
  describe "has_unpublished_ancestor" do
    it "indexes the 'has_unpublished_ancestor' property" do
      ao = build(:json_archival_object,
                 'uri' => '/repositories/2/archival_objects/123',
                 'title' => "AO with unpublished ancestor",
                 'repository' => {
                   'ref' => '/repositories/5',
                   '_resolved' => {
                     'repo_code' => 'woop',
                   },
                 },
                 'publish' => true,
                 'has_unpublished_ancestor' => true,
                 'instances' => [],
                 'resource' => "/repositories/5/resources/1")

      indexer.prepare_docs([ao])

      doc = indexer.records[0]
      expect(doc.fetch('publish')).to be_falsey
    end
  end

  describe "identifiers" do
    it "indexes concatenated four part ids as identifiers" do
      records = []

      ['accession', 'resource'].each do |t|
        records << build(:"json_#{t}",
                       'uri' => "/repositories/2/#{t}s/1",
                       'title' => "Test #{t}",
                       'repository' => {
                         'ref' => '/repositories/2',
                         '_resolved' => {
                           'repo_code' => 'test',
                         },
                       },
                       'id_0' => '0',
                       'id_1' => '1',
                       'id_2' => '2',
                       'id_3' => '3',
                       'instances' => [])
      end

      indexer.prepare_docs(records)

      doc = indexer.records
      doc.each do |d|
        expect(d.fetch('identifier')).to eq('0-1-2-3')
      end
    end

    it "indexes component unique ids as identifiers" do
      records = []

      ['archival_object', 'digital_object_component'].each do |t|
        parent_type = (t == 'archival_object') ? 'resource' : 'digital_object'
        records << build(:"json_#{t}",
                       'uri' => "/repositories/2/#{t}s/1",
                       'title' => "Test #{t}",
                       'repository' => {
                         'ref' => '/repositories/2',
                         '_resolved' => {
                           'repo_code' => 'test',
                         },
                       },
                       'component_id' => '0123',
                       "#{parent_type}" => "/repositories/2/#{parent_type}s/1")
      end

      indexer.prepare_docs(records)

      doc = indexer.records
      doc.each do |d|
        expect(d.fetch('identifier')).to eq('0123')
      end
    end

    it "indexes digital object id as identifier" do
      digital_object = build(:json_digital_object,
                     'uri' => "/repositories/2/digital_objects/1",
                     'title' => "Test Digital Object",
                     'repository' => {
                       'ref' => '/repositories/2',
                       '_resolved' => {
                         'repo_code' => 'test',
                       },
                     },
                     'digital_object_id' => '0123')

      indexer.prepare_docs([digital_object])

      doc = indexer.records[0]
      expect(doc.fetch('identifier')).to eq('0123')
    end
  end
end
