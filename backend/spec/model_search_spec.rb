require 'spec_helper'

describe Search do

  let(:repo) {
    create(:repo)
  }

  let(:aq_notes) {
    build(:json_advanced_query,
          query: build(:json_field_query,
                       field: 'notes',
                       value: 'foobar',
                       literal: false,
                       comparator: 'contains',
                       negated: false))
  }

  let(:params) {
    {
      aq: aq_notes,
      "q.op": "AND",
      fields: ["notes"],
      page: 1,
      page_size: 1
    }
  }

  let(:params_csv) {
    {
      aq: aq_notes,
      "q.op": "AND",
      fields: ["notes"],
      page: 1,
      page_size: 1,
      dt: "csv"
    }
  }

  it "can build a url for solr to search the notes field" do
    allow(Solr).to receive(:search) { |solr_query|
      solr_url = solr_query.to_solr_url
      params = URI.decode_www_form(solr_url.query)
      expect(params.find {|param| param.first == 'q'}[1]).to eq "notes:(foobar)"
      expect(params.find {|param| param.first == 'qf'}[1]).to match /fullrecord$/
    }

    Search.search(params, repo.id)
  end

  context "when AppConfig[:limit_csv_fields] = false" do

    before do
      AppConfig[:limit_csv_fields] = false
    end

    it "includes fl for json data type query" do
      allow(Solr).to receive(:search) { |solr_query|
        solr_url = solr_query.to_solr_url
        params = URI.decode_www_form(solr_url.query)
        expect(params.find {|param| param.first == 'q'}[1]).to eq "notes:(foobar)"
        expect(params.find {|param| param.first == 'qf'}[1]).to match /fullrecord$/
        expect(params.find {|param| param.first == 'fl'}[1]).to eq "notes"
      }
      Search.search(params, repo.id)
    end

    it "excludes fl for csv data type query" do
      allow(Solr).to receive(:search) { |solr_query|
        solr_url = solr_query.to_solr_url
        params = URI.decode_www_form(solr_url.query)
        expect(params.find {|param| param.first == 'q'}[1]).to eq "notes:(foobar)"
        expect(params.find {|param| param.first == 'qf'}[1]).to match /fullrecord$/
        expect(params.find {|param| param.first == 'fl'}).to be_nil
      }
      Search.search(params_csv, repo.id)
    end
  end

  context "when AppConfig[:limit_csv_fields] = true" do

    before do
      AppConfig[:limit_csv_fields] = true
    end

    it "includes fl for json data type query" do
      allow(Solr).to receive(:search) { |solr_query|
        solr_url = solr_query.to_solr_url
        params = URI.decode_www_form(solr_url.query)
        expect(params.find {|param| param.first == 'q'}[1]).to eq "notes:(foobar)"
        expect(params.find {|param| param.first == 'qf'}[1]).to match /fullrecord$/
        expect(params.find {|param| param.first == 'fl'}[1]).to eq "notes"
      }
      Search.search(params, repo.id)
    end

    it "include fl for csv data type query" do
      allow(Solr).to receive(:search) { |solr_query|
        solr_url = solr_query.to_solr_url
        params = URI.decode_www_form(solr_url.query)
        expect(params.find {|param| param.first == 'q'}[1]).to eq "notes:(foobar)"
        expect(params.find {|param| param.first == 'qf'}[1]).to match /fullrecord$/
        expect(params.find {|param| param.first == 'fl'}[1]).to eq "notes"
      }
      Search.search(params_csv, repo.id)
    end
  end

  it "can build a url for solr to search the notes field while protecting unpublished data from the public user" do
    allow(Solr).to receive(:search) { |solr_query|
      solr_url = solr_query.to_solr_url
      params = URI.decode_www_form(solr_url.query)
      expect(params.find {|param| param.first == 'q'}[1]).to eq "notes_published:(foobar)"
      expect(params.find {|param| param.first == 'qf'}[1]).to match /fullrecord_published/
    }
    as_test_user(User.PUBLIC_USERNAME) do
      Search.search(params, repo.id)
    end
  end

  context "public user search params" do
    let(:public_params) { {q: "foo", page: 1, page_size: 1} }

    def public_search(extra)
      as_test_user(User.PUBLIC_USERNAME) do
        Search.search(public_params.merge(extra), repo.id)
      end
    end

    def solr_params_for(extra)
      captured = nil
      allow(Solr).to receive(:search) { |solr_query|
        captured = URI.decode_www_form(solr_query.to_solr_url.query)
        {'results' => []}
      }
      public_search(extra)
      captured
    end

    def filter(query)
      {'query' => query}
    end

    it "keeps keyword searches off staff only fields" do
      uf = solr_params_for({}).assoc('uf')[1].split(' ')

      expect(uf).to include('*', '-_query_', '-fullrecord', '-notes', '-agents_text', '-created_by')
    end

    it "does not check staff search params" do
      sort = "termfreq(notes,'x') desc"
      allow(Solr).to receive(:search) { |solr_query|
        params = URI.decode_www_form(solr_query.to_solr_url.query)
        expect(params.assoc('uf')).to be_nil
        expect(params.assoc('sort')[1]).to eq(sort)
        {'results' => []}
      }

      Search.search(public_params.merge(sort: sort), repo.id)
    end

    it "accepts plain field sorts" do
      ['title_sort asc', 'title_sort asc, year_sort DESC', ''].each do |sort|
        expect { solr_params_for(sort: sort) }.not_to raise_error
      end
    end

    it "rejects other sorts" do
      ["termfreq(notes,'x') desc", "query({!lucene v='notes:x*'},0) desc", 'created_by asc', 'title_sort', 'title_sort up'].each do |sort|
        expect { public_search(sort: sort) }.to raise_error(BadParamsException), sort
      end
    end

    it "rejects quotes and backslashes in type, root_record and exclude" do
      expect { public_search(type: ['resource" OR notes:"x']) }.to raise_error(BadParamsException)
      expect { public_search(root_record: '/repositories/2/resources/1" OR notes:"x') }.to raise_error(BadParamsException)
      expect { public_search(exclude: ['x\\']) }.to raise_error(BadParamsException)
    end

    it "accepts the text and range filters the PUI builds" do
      query = {'jsonmodel_type' => 'boolean_query', 'op' => 'AND', 'subqueries' => [
                 {'jsonmodel_type' => 'field_query', 'field' => 'primary_type', 'value' => 'resource'},
                 {'jsonmodel_type' => 'range_query', 'field' => 'years', 'from' => '1900', 'to' => '*'}
               ]}

      expect { solr_params_for(filter: filter(query)) }.not_to raise_error
    end

    it "filters on the published version of fields with unpublished content" do
      {'notes' => 'notes_published', 'agents_text' => 'published_agents_u_stext', 'creators' => 'published_creators_u_stext'}.each do |field, published|
        query = {'jsonmodel_type' => 'field_query', 'field' => field, 'value' => 'x'}
        expect(solr_params_for(filter: filter(query))).to include(['fq', "#{published}:(\"x\")"]), field
      end
    end

    it "rejects filters on staff only fields" do
      %w[created_by last_modified_by json].each do |field|
        query = {'jsonmodel_type' => 'field_query', 'field' => field, 'value' => 'x'}
        expect { public_search(filter: filter(query)) }.to raise_error(BadParamsException), field
      end
    end

    it "maps field names in queries and search within to published fields" do
      expect(solr_params_for(q: 'title:(notes:x)').assoc('q')[1]).to eq('title:(notes_published:x)')
      expect(solr_params_for(filter_query: ['title:(notes:x)']).map(&:last)).to include('{!type=edismax}title:(notes_published:x)')
    end

    it "rejects queries and search within naming staff only fields" do
      expect { public_search(q: 'title:(created_by:admin)') }.to raise_error(BadParamsException)
      expect { public_search(filter_query: ['title:(created_by:admin)']) }.to raise_error(BadParamsException)
    end

    it "does not rewrite staff queries" do
      allow(Solr).to receive(:search) { |solr_query|
        expect(URI.decode_www_form(solr_query.to_solr_url.query).assoc('q')[1]).to eq('title:(notes:x)')
        {'results' => []}
      }

      Search.search(public_params.merge(q: 'title:(notes:x)'), repo.id)
    end

    it "rejects facets on staff only fields" do
      expect { solr_params_for(facet: ['primary_type', 'published_agents']) }.not_to raise_error
      expect { public_search(facet: ['agents']) }.to raise_error(BadParamsException)
    end

    it "rejects filters with other query types, field names or range bounds" do
      [
        {'jsonmodel_type' => 'field_query', 'field' => 'title:x OR notes', 'value' => 'x'},
        {'jsonmodel_type' => 'field_query', 'field' => 'keyword', 'value' => 'x'},
        {'jsonmodel_type' => 'range_query', 'field' => 'years', 'from' => '* TO *] OR notes:[x', 'to' => '*'},
        {'jsonmodel_type' => 'boolean_field_query', 'field' => 'publish', 'value' => 'true OR x*'},
        {'jsonmodel_type' => 'boolean_query', 'op' => 'AND', 'subqueries' => [
          {'jsonmodel_type' => 'field_query', 'field' => 'primary_type', 'value' => 'resource'},
          {'jsonmodel_type' => 'date_field_query', 'field' => 'create_time', 'value' => '2020'}
        ]}
      ].each do |query|
        expect { public_search(filter: filter(query)) }.to raise_error(BadParamsException), query.to_s
      end
    end
  end

  context "Search result CSV export" do

    let(:mock_search_results) {
      {
        "results" => [
          {
            "json" => build(:json_resource).to_json
          }
        ]
      }
    }

    let(:mock_empty_results) {
      {
        "results" => []
      }
    }

    it "uses the extended CSV export when enabled" do
      allow(AppConfig).to receive(:[]).and_call_original
      allow(AppConfig).to receive(:[]).with(:extended_csv_export_enabled).and_return(true)

      allow(Search).to receive(:search).with(hash_including(:page => 1), repo.id).and_return(mock_search_results)
      allow(Search).to receive(:search).with(hash_including(:page => 2), repo.id).and_return(mock_empty_results)

      csv = ""
      Search.search_csv({:page => 1, :page_size => 10}, repo.id).each do |csv_chunk|
        csv << csv_chunk
      end

      expect(csv).to include("dates::0::")
    end

    it "uses the Solr CSV writer when csv_export_use_solr_writer is requested (ANW-2791)" do
      allow(AppConfig).to receive(:[]).and_call_original
      allow(AppConfig).to receive(:[]).with(:extended_csv_export_enabled).and_return(true)

      expect(Search).to receive(:search_csv_solr).with(hash_including(:fields => ['barcode_u_sstr']), repo.id)
      expect(Search).not_to receive(:extended_csv_export)

      Search.search_csv({:fields => ['barcode_u_sstr'], :csv_export_use_solr_writer => 'true', :dt => 'csv'}, repo.id)
    end

    it "uses the extended CSV export for field-limited requests without csv_export_use_solr_writer (ANW-2924)" do
      allow(AppConfig).to receive(:[]).and_call_original
      allow(AppConfig).to receive(:[]).with(:extended_csv_export_enabled).and_return(true)

      allow(Search).to receive(:search).with(hash_including(:page => 1), repo.id).and_return(mock_search_results)
      allow(Search).to receive(:search).with(hash_including(:page => 2), repo.id).and_return(mock_empty_results)

      expect(Search).not_to receive(:search_csv_solr)

      csv = ""
      Search.search_csv({:fields => ['title'], :page => 1, :page_size => 10}, repo.id).each do |csv_chunk|
        csv << csv_chunk
      end

      expect(csv).to include("dates::0::")
    end

  end
end
