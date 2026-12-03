require 'spec_helper'
require 'rails_helper'

describe 'JSON-LD metadata', js: false do
  before(:all) do
    @now = Time.now.to_i

    published_agent = create(:agent_person,
                             publish: true,
                             names: [build(:name_person, primary_name: "PublishedCreator#{@now}", sort_name: "PublishedCreator#{@now}")])
    unpublished_agent = create(:agent_person,
                               publish: false,
                               names: [build(:name_person, primary_name: "UnpublishedCreator#{@now}", sort_name: "UnpublishedCreator#{@now}")])

    notes = [
      build(:json_note_singlepart, type: 'abstract', publish: false, content: ["UnpublishedAbstract#{@now}"]),
      build(:json_note_multipart, type: 'scopecontent', publish: true,
            subnotes: [build(:json_note_text, publish: true, content: "PublishedScope#{@now}")]),
      build(:json_note_multipart, type: 'relatedmaterial', publish: true,
            subnotes: [build(:json_note_text, publish: true, content: "PublishedRelated#{@now}"),
                       build(:json_note_text, publish: false, content: "UnpublishedRelated#{@now}")])
    ]

    linked_agents = [
      {'role' => 'creator', 'ref' => published_agent.uri},
      {'role' => 'creator', 'ref' => unpublished_agent.uri},
      {'role' => 'subject', 'ref' => unpublished_agent.uri, 'terms' => []}
    ]

    @resource = create(:resource, publish: true, notes: notes, linked_agents: linked_agents)
    @archival_object = create(:archival_object, publish: true, resource: {'ref' => @resource.uri},
                              notes: notes, linked_agents: linked_agents)

    @agent = create(:agent_person,
                    publish: true,
                    notes: [build(:json_note_bioghist, publish: true,
                                  subnotes: [build(:json_note_text, publish: true, content: "PublishedBio#{@now}")]),
                            build(:json_note_bioghist, publish: false,
                                  subnotes: [build(:json_note_text, publish: true, content: "UnpublishedBio#{@now}")])],
                    related_agents: [
                      {'jsonmodel_type' => 'agent_relationship_associative', 'relator' => 'is_associative_with', 'ref' => published_agent.uri},
                      {'jsonmodel_type' => 'agent_relationship_associative', 'relator' => 'is_associative_with', 'ref' => unpublished_agent.uri},
                      {'jsonmodel_type' => 'agent_relationship_parentchild', 'relator' => 'is_child_of', 'ref' => unpublished_agent.uri}
                    ])

    run_indexers
  end

  def json_ld
    Nokogiri::HTML(page.html).css('script[type="application/ld+json"]').map(&:text).join
  end

  [:@resource, :@archival_object].each do |record|
    it "lists only published notes and agents on the #{record.to_s.delete('@')} page" do
      visit(instance_variable_get(record).uri)
      metadata = json_ld

      expect(metadata).to include("PublishedScope#{@now}", "PublishedRelated#{@now}", "PublishedCreator#{@now}")
      expect(metadata).not_to include("UnpublishedAbstract#{@now}")
      expect(metadata).not_to include("UnpublishedRelated#{@now}")
      expect(metadata).not_to include("UnpublishedCreator#{@now}")
    end
  end

  it 'lists only published notes and related agents on the agent page' do
    visit(@agent.uri)

    expect(json_ld).to include("PublishedBio#{@now}", "PublishedCreator#{@now}")
    expect(json_ld).not_to include("UnpublishedBio#{@now}")
    expect(page).to have_css('#related_agents_list a', text: "PublishedCreator#{@now}")
    expect(page.html).not_to include("UnpublishedCreator#{@now}")
  end
end
