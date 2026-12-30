# frozen_string_literal: true

require 'spec_helper'
require 'rails_helper'

describe 'Linked agents show accessibility', js: true do
  before(:all) do
    @repository = create(:repo, repo_code: "linked_agents_show_a11y_#{Time.now.to_i}")
    set_repo @repository
  end

  before(:each) do
    login_admin_and_select_repository(@repository)
  end

  def visit_resource_show(resource)
    visit "resources/#{resource.id}"
    expect(page).to have_css('#resource_linked_agents_')
  end

  it 'does not render an empty description list when a linked agent has no terms or title' do
    agent = create(:agent_person)
    resource = create(
      :resource,
      title: "Resource without linked-agent details #{Time.now.to_i}",
      linked_agents: [
        { 'ref' => agent.uri, 'role' => 'creator' }
      ]
    )

    visit_resource_show(resource)

    aggregate_failures do
      within '#resource_linked_agents_' do
        expect(page).to have_css('table thead th', text: 'Terms/Subdivisions')
        expect(page).to have_css('table tbody tr', count: 1)
        expect(page).to have_no_css('dl')
      end

      expect(page).to be_axe_clean.within('#resource_linked_agents_')
    end
  end

  it 'does not render a description list when the linked-agent title is blank' do
    agent = create(:agent_person)
    resource = create(
      :resource,
      title: "Resource with blank linked-agent title #{Time.now.to_i}",
      linked_agents: [
        { 'ref' => agent.uri, 'role' => 'creator', 'title' => '' }
      ]
    )

    visit_resource_show(resource)

    within '#resource_linked_agents_' do
      aggregate_failures do
        expect(page).to have_css('table tbody tr', count: 1)
        expect(page).to have_no_css('dl')
      end
    end
  end

  it 'renders terms inside a description list when a linked agent has terms' do
    agent = create(:agent_person)
    term_text = "Subdivision term #{Time.now.to_i}"
    resource = create(
      :resource,
      title: "Resource with linked-agent terms #{Time.now.to_i}",
      linked_agents: [
        {
          'ref' => agent.uri,
          'role' => 'subject',
          'terms' => [
            build(:term, term: term_text, term_type: 'function')
          ]
        }
      ]
    )

    visit_resource_show(resource)

    aggregate_failures do
      within '#resource_linked_agents_' do
        expect(page).to have_css('table thead th', text: 'Terms/Subdivisions')
        expect(page).to have_css('dl')
        expect(page).to have_css('dt', text: 'Terms')
        expect(page).to have_css('dd', text: term_text)
      end

      expect(page).to be_axe_clean.within('#resource_linked_agents_')
    end
  end

  it 'renders the title inside a description list when a linked agent has a title' do
    agent = create(:agent_person)
    agent_title = "Authoritative work title #{Time.now.to_i}"
    resource = create(
      :resource,
      title: "Resource with linked-agent title #{Time.now.to_i}",
      linked_agents: [
        {
          'ref' => agent.uri,
          'role' => 'creator',
          'title' => agent_title
        }
      ]
    )

    visit_resource_show(resource)

    aggregate_failures do
      within '#resource_linked_agents_' do
        expect(page).to have_css('dl')
        expect(page).to have_css('dt', text: 'Title')
        expect(page).to have_css('dd', text: agent_title)
      end

      expect(page).to be_axe_clean.within('#resource_linked_agents_')
    end
  end
end
