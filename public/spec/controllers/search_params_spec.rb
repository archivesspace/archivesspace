require 'spec_helper'

describe 'Search params', type: :controller do
  before(:all) do
    @now = Time.now.to_i
    @repo = create(:repo, repo_code: "search_params_#{@now}", publish: true)
    set_repo @repo
    @unpublished_token = "zqxunpublished#{@now}"
    @published_token = "zqxpublished#{@now}"
    @unpublished_prefix = "#{@unpublished_token[0..-3]}*"
    @published_prefix = "#{@published_token[0..-3]}*"
    @subject = create(:subject, terms: [build(:term, term: %Q{Interviews with "The Boss" #{@now}})])
    @unpublished_agent_token = "zqxhiddenagent#{@now}"
    @published_agent_token = "zqxshownagent#{@now}"
    @unpublished_agent = create(:agent_person, publish: false,
      names: [build(:name_person, primary_name: "#{@unpublished_agent_token} #{@now}")])
    @published_agent = create(:agent_person, publish: true,
      names: [build(:name_person, primary_name: @published_agent_token)])
    @resource = create(:resource,
      title: "Search params resource #{@now}",
      publish: true,
      subjects: [{ 'ref' => @subject.uri }],
      linked_agents: [
        { 'ref' => @unpublished_agent.uri, 'role' => 'creator' },
        { 'ref' => @published_agent.uri, 'role' => 'creator' }
      ],
      notes: [
        build(:json_note_multipart, publish: false,
              subnotes: [build(:json_note_text, content: "unpublished #{@unpublished_token}", publish: false)]),
        build(:json_note_multipart, publish: true,
              subnotes: [build(:json_note_text, content: "published #{@published_token}", publish: true)])
      ]
    )
    @ao = create(:archival_object, resource: { 'ref' => @resource.uri }, ref_id: "ref:#{@now}", publish: true)
    @creator_token = "zqxclasscreator#{@now}"
    creator = create(:agent_person, publish: true, names: [build(:name_person, primary_name: @creator_token)])
    @classification = create(:classification, title: "Search params classification #{@now}", creator: { 'ref' => creator.uri })
    run_indexers
  end

  def hits
    results = controller.instance_variable_get(:@results)
    results.is_a?(Array) || results.nil? ? 0 : results['total_hits']
  end

  describe SearchController do
    def search(params)
      get(:search, params: { q: ['*'], op: [''], field: [''] }.merge(params))
      hits
    end

    it 'finds a word of a published note' do
      expect(search(q: [@published_token], field: ['notes'])).to eq(1)
    end

    it 'does not find a word of an unpublished note' do
      ['', 'notes', 'fullrecord', 'notes_published OR notes', 'notes:x OR notes'].each do |field|
        expect(search(q: [@unpublished_token], field: [field])).to eq(0), field
      end
    end

    it 'does not find a word of an unpublished note through a facet filter' do
      ['notes', 'fullrecord'].each do |filter_field|
        expect(search(filter_fields: [filter_field], filter_values: [@unpublished_token])).to eq(0), filter_field
      end
    end

    it 'does not find a word of an unpublished note through a search within' do
      ["notes:#{@unpublished_token}", "fullrecord:#{@unpublished_token}"].each do |filter_q|
        expect(search(filter_q: [filter_q])).to eq(0), filter_q
      end
      expect(search(filter_q: ["notes_published:#{@published_token}"])).to eq(1)
    end

    it 'finds published text with wildcards and boolean operators' do
      expect(search(q: [@published_prefix])).to eq(1)
      expect(search(q: [@published_prefix], field: ['notes'])).to eq(1)
      expect(search(q: ["zqxnomatch#{@now} OR #{@published_token}"])).to eq(1)
      expect(search(filter_q: ["notes_published:#{@published_prefix}"])).to eq(1)
    end

    it 'combines advanced search rows' do
      expect(search(q: [@published_prefix, @now.to_s], op: ['', 'AND'], field: ['notes', 'title'])).to eq(1)
      expect(search(q: [@published_prefix, "zqxnomatch#{@now}"], op: ['', 'AND'], field: ['notes', 'title'])).to eq(0)
    end

    it 'sorts and filters with the PUI options' do
      ['title_sort asc', 'year_sort desc', 'identifier asc', ''].each do |sort|
        expect(search(q: [@published_token], sort: sort)).to eq(1), sort
      end
      expect(search(q: [@published_token], filter_fields: ['primary_type'], filter_values: ['resource'])).to eq(1)
    end

    it 'searches within text with a colon after a word that is no field name' do
      expect(search(q: [@published_token], filter_q: ['Search Params: resource'])).to eq(1)
      expect(search(q: [@published_token], filter_q: ["resource #{@now}: params"])).to eq(1)
    end

    it 'finds and highlights the published creator of a classification' do
      expect(search(filter_q: ["agents_text:#{@creator_token}"])).to eq(1)

      search(q: ["classification #{@now} OR #{@creator_token}"])
      record = controller.instance_variable_get(:@results).records.find { |r| r.uri == @classification.uri }
      expect(record.highlights['agents_text'].join).to include(@creator_token)
    end

    it 'does not find an unpublished note with wildcards' do
      ['', 'notes', 'fullrecord'].each do |field|
        expect(search(q: [@unpublished_prefix], field: [field])).to eq(0), field
      end
      expect(search(filter_q: ["notes:#{@unpublished_prefix}"])).to eq(0)
    end

    it 'finds a record by the name of a published creator' do
      expect(search(q: [@published_agent_token], field: ['creators'])).to eq(1)
    end

    it 'does not find a record by the name of an unpublished creator' do
      expect(search(q: [@unpublished_agent_token], field: ['creators'])).to eq(0)
    end

    it 'does not find a record by the name of an unpublished creator through a facet filter' do
      expect(search(filter_fields: ['creators_text'], filter_values: [@unpublished_agent_token])).to eq(0)
    end

    it 'does not show the name of an unpublished agent in highlights' do
      expect(search(q: [@now.to_s])).to be > 0

      highlights = controller.instance_variable_get(:@results).records.map(&:highlights).compact
      expect(highlights.flat_map(&:values).flatten.join(' ')).not_to include(@unpublished_agent_token)
    end
  end

  describe SubjectsController do
    def show(params = {})
      get(:show, params: { slug_or_id: @subject.id, id: @subject.id }.merge(params))
      hits
    end

    it 'finds the records of a subject with a quote in its title' do
      expect(show).to eq(1)
    end

    it 'ignores record types that are not plain names' do
      expect(show(recordtypes: ["resource) AND notes:(#{@unpublished_token}"])).to eq(1)
      expect(controller.instance_variable_get(:@query)).not_to include(@unpublished_token)
    end

    it 'ignores filter years that are not 1 to 4 digits' do
      expect(show(filter_from_year: '*] OR (publish:true')).to eq(1)
      expect(controller.instance_variable_get(:@query)).not_to include('publish:true')
    end
  end

  describe ResourcesController do
    def resolve(ref_id)
      repo_id = @resource.uri[%r{/repositories/(\d+)/}, 1]
      get(:resolve, params: { rid: repo_id, id: @resource.id, ref_id: ref_id })
    end

    it 'resolves a ref_id with a colon to its archival object' do
      resolve(@ao.ref_id)

      expect(response).to redirect_to(@ao.uri)
    end

    it 'does not resolve a ref_id with query syntax' do
      resolve("nosuchref OR ref_id:#{@ao.ref_id.sub(':', '\:')}")

      expect(response.status).to eq(404)
    end
  end
end
