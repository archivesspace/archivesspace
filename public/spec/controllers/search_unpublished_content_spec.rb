require 'spec_helper'

# Review of the SPCSCR-49 fix: ways an anonymous search still reaches unpublished
# content on a published record. Examples marked in comments fail until fixed.
describe 'Search unpublished content', type: :controller do
  render_views

  before(:all) do
    @now = Time.now.to_i
    @repo = create(:repo, repo_code: "search_unpublished_content_#{@now}", publish: true)
    set_repo @repo

    @title_token = "zqxtitle#{@now}"
    @hidden_source = "Zqxsource#{@now} Hiddensource#{@now}"
    @hidden_creator = "Zqxcreator#{@now} Hiddencreator#{@now}"
    @public_creator = "Zqxpublic#{@now} Visiblecreator#{@now}"
    @hidden_note = "Zqxnote#{@now} Hiddennote#{@now}"
    @nomatch = "zqxnomatch#{@now}"
    @note_word = "Hiddennote#{@now}"
    @note_prefix = 'Hiddenn'
    @source_word = "Hiddensource#{@now}"

    @secret_source_agent = agent(@hidden_source, publish: false)
    @secret_creator_agent = agent(@hidden_creator, publish: false)
    @public_creator_agent = agent(@public_creator, publish: true)

    @subject = create(:subject, terms: [build(:term, term: "Probe subject #{@now}")])
    @resource = create(:resource,
      title: "Unpublished content resource #{@title_token}",
      publish: true,
      subjects: [{ 'ref' => @subject.uri }],
      linked_agents: [
        { 'role' => 'source', 'ref' => @secret_source_agent.uri },
        { 'role' => 'creator', 'ref' => @secret_creator_agent.uri },
        { 'role' => 'creator', 'ref' => @public_creator_agent.uri }
      ],
      notes: [
        build(:json_note_multipart, publish: false,
              subnotes: [build(:json_note_text, content: @hidden_note, publish: false)])
      ]
    )

    @sort_token = "zqxsort#{@now}"
    @sorted = [['Aaa', "Zzzcreator#{@now}"], ['Bbb', "Aaacreator#{@now}"]].map do |title, creator|
      create(:resource,
        title: "#{title} #{@sort_token}",
        publish: true,
        linked_agents: [{ 'role' => 'creator', 'ref' => agent(creator, publish: false).uri }])
    end

    run_indexers
  end

  def agent(name, publish:)
    create(:agent_person,
      names: [JSONModel(:name_person).new(primary_name: name, name_order: 'direct')],
      publish: publish,
      dates_of_existence: [])
  end

  describe SearchController do
    def search(params)
      get(:search, params: { q: ['*'], op: [''], field: [''] }.merge(params))
    end

    def found(params)
      search(params)
      return [] unless response.status == 200

      controller.instance_variable_get(:@results).records.map(&:uri)
    end

    def highlights
      controller.instance_variable_get(:@results).records.find { |r| r.uri == @resource.uri }.highlights
    end

    describe 'highlighting (hl.fl=*)' do
      it 'does not match the resource on the name of an unpublished agent' do
        expect(found(q: ['zqxsour*'])).to be_empty
        expect(found(q: ['zqxcrea*'])).to be_empty
      end

      it 'shows the name of a published agent under "Found in"' do
        search(q: ["#{@title_token} OR zqxpubl*"])

        expect(response.body).to include("Visiblecreator#{@now}")
      end

      # fails: the page prints "Found in Agents: Zqxsource... Hiddensource..."
      it 'does not show the name of an unpublished agent of another role' do
        expect(found(q: ["#{@title_token} OR zqxsour*"])).to eq([@resource.uri])

        expect(response.body).not_to include(@source_word)
      end

      # fails: the page prints the name under "Found in Agents" and "Found in Creators"
      it 'does not show the name of an unpublished creator' do
        expect(found(q: ["#{@title_token} OR zqxcrea*"])).to eq([@resource.uri])

        expect(response.body).not_to include("Hiddencreator#{@now}")
      end

      # fails: one request lists every unpublished agent whose name starts with z
      it 'does not show unpublished agent names for a one letter wildcard' do
        search(q: ["#{@title_token} OR z*"])

        expect(response.body).not_to include(@source_word)
        expect(response.body).not_to include("Hiddencreator#{@now}")
      end

      # fails: the backend sends the note text in the "notes" and "summary"
      # highlights. The page does not print them, having no label for either.
      it 'does not receive the text of an unpublished note in the highlights' do
        expect(found(q: ["#{@title_token} OR zqxnot*"])).to eq([@resource.uri])

        expect(highlights.to_s).not_to include(@note_word)
        expect(response.body).not_to include(@note_word)
      end
    end

    describe 'creators and creators_text' do
      it 'finds the resource by the name of its published creator' do
        expect(found(q: ["Visiblecreator#{@now}"], field: ['creators_text'])).to eq([@resource.uri])
      end

      # fails: 1 hit, and the hit prints the name under "Found in Creators"
      it 'does not find the resource by the name of its unpublished creator' do
        %w[creators_text creators].each do |field|
          expect(found(q: ["Hiddencreator#{@now}"], field: [field])).to be_empty, field
          expect(found(q: ['zqxcrea*'], field: [field])).to be_empty, "#{field} with a wildcard"
        end
      end

      # fails: 1 hit
      it 'does not find the resource through a facet filter on its unpublished creator' do
        expect(found(q: [@title_token], filter_fields: ['creators'], filter_values: [@hidden_creator])).to be_empty
      end

      # fails: 1 hit
      it 'does not find the resource through a search within on its unpublished creator' do
        expect(found(q: [@title_token], filter_q: ['creators_text:zqxcrea*'])).to be_empty
        expect(found(q: [@title_token], filter_q: ["creators:\"#{@hidden_creator}\""])).to be_empty
      end

      # fails: the two orders differ, so the order follows the unpublished names
      it 'does not order results by the names of unpublished creators' do
        ascending = found(q: [@sort_token], sort: 'creators asc')
        descending = found(q: [@sort_token], sort: 'creators desc')

        expect(ascending).to eq(descending)
      end
    end

    describe 'a staff-only field inside a group' do
      it 'still finds the resource when the group uses a public field name' do
        expect(found(q: [@title_token], filter_q: ["title:(#{@title_token})"])).to eq([@resource.uri])
      end

      it 'finds nothing when the group names a staff field with an absent word' do
        expect(found(q: [@title_token], filter_q: ["title:(notes:#{@nomatch})"])).to be_empty
      end

      # fails: 1 hit via filter_q
      it 'does not find the resource through a nested notes field query' do
        expect(found(q: [@title_token], filter_q: ["title:(notes:#{@note_word})"])).to be_empty
      end

      # fails: 1 hit
      it 'does not find the resource through a nested notes prefix query' do
        expect(found(q: [@title_token], filter_q: ["title:(notes:#{@note_prefix}*)"])).to be_empty
      end

      # fails: 1 hit
      it 'does not find the resource through a nested notes regex query' do
        expect(found(q: [@title_token], filter_q: ["title:(notes:/#{@note_prefix}.*/)"])).to be_empty
      end

      # fails: 1 hit
      it 'does not find the resource through a nested fullrecord field query' do
        expect(found(q: [@title_token], filter_q: ["title:(fullrecord:#{@note_word})"])).to be_empty
      end

      # fails: Solr parses no\tes and \u006eotes as notes
      it 'does not find the resource when the notes field name is escaped' do
        expect(found(q: [@title_token], filter_q: ["title:(no\\tes:#{@note_word})"])).to be_empty
        expect(found(q: [@title_token], filter_q: ["title:(\\u006eotes:#{@note_word})"])).to be_empty
        expect(found(q: [@title_token], filter_q: ["title:(notes :#{@note_word})"])).to be_empty
      end

      # fails: negated real word and absent word return different hit sets (oracle)
      it 'does not answer differently for negated notes queries' do
        with_word = found(q: [@title_token], filter_q: ["title:(-notes:#{@note_word})"])
        without_word = found(q: [@title_token], filter_q: ["title:(-notes:#{@nomatch})"])

        expect(with_word).to eq(without_word)
      end

      # fails: 1 hit (agents_text); agents and agent_uris not checked via PUI in plan
      it 'does not find the resource through nested agent or staff field queries' do
        expect(found(q: [@title_token], filter_q: ["title:(agents_text:#{@source_word})"])).to be_empty
        expect(found(q: [@title_token], filter_q: ["title:(agents:\"#{@hidden_source}\")"])).to be_empty
        expect(found(q: [@title_token], filter_q: ["title:(agent_uris:\"#{@secret_source_agent.uri}\")"])).to be_empty
        expect(found(q: [@title_token], filter_q: ['title:(created_by:admin)'])).to be_empty
      end
    end
  end

  describe SubjectsController do
    def show(params = {})
      get(:show, params: { slug_or_id: @subject.id, id: @subject.id }.merge(params))
    end

    def found_on_subject(params = {})
      show(params)
      return [] unless response.status == 200

      results = controller.instance_variable_get(:@results)
      return [] if results.is_a?(Array) || results.nil? || results['total_hits'].to_i == 0

      results.records.map(&:uri)
    end

    # fails: res_id breakout reaches notes inside a group on the raw q path
    it 'does not find the resource when res_id injects a nested notes query' do
      injection = "x\" OR types:\"pui\" AND title:(notes:#{@note_word}) AND types:\"pui"
      expect(found_on_subject(res_id: injection)).to be_empty
      expect(found_on_subject(res_id: injection.sub(@note_word, @nomatch))).to be_empty
    end
  end
end
