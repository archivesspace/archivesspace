require 'spec_helper'
require 'rails_helper'

describe AgentsController, type: :controller do
  before(:each) do
    set_repo($repo)
    apply_session_to_controller(controller, 'admin', 'admin')
  end

  def link_agent_to_new_accession_in_repo(agent, repo)
    set_repo(repo)
    create(:json_accession, 'linked_agents' => [{ 'ref' => agent.uri, 'role' => 'source' }])
    set_repo($repo)
  end

  it 'returns only the selected agents that are linked in another repository' do
    other_repo = create(:repo, :repo_code => "other_repo_#{Time.now.to_i}", publish: true)
    set_repo($repo)

    cross_repo_person = create(:json_agent_person)
    cross_repo_family = create(:json_agent_family)
    same_repo_person = create(:json_agent_person)
    unlinked_person = create(:json_agent_person)

    link_agent_to_new_accession_in_repo(cross_repo_person, other_repo)
    link_agent_to_new_accession_in_repo(cross_repo_family, other_repo)
    link_agent_to_new_accession_in_repo(same_repo_person, $repo)

    get :bulk_delete_cross_repo_check, params: {
      record_uris: [cross_repo_person.uri, cross_repo_family.uri, same_repo_person.uri, unlinked_person.uri]
    }

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body).map {|agent| agent['uri']})
      .to contain_exactly(cross_repo_person.uri, cross_repo_family.uri)
  end

  it 'ignores URIs that are not agents' do
    accession = create(:json_accession)

    get :bulk_delete_cross_repo_check, params: { record_uris: [accession.uri] }

    expect(JSON.parse(response.body)).to eq([])
  end

  it 'rejects requests with more URIs than the maximum page size' do
    uris = Array.new(AppConfig[:max_page_size].to_i + 1) {|i| "/agents/people/#{i + 1}" }

    get :bulk_delete_cross_repo_check, params: { record_uris: uris }

    expect(response).to have_http_status(:bad_request)
  end
end
