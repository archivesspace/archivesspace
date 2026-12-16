# frozen_string_literal: true

require 'spec_helper'
require 'rails_helper'

describe 'Modal focus return', js: true do
  let(:repo) { create(:repo, repo_code: "modal_focus_#{SecureRandom.hex(4)}") }
  let(:more_menu_toggle_selector) { '#other-dropdown > .dropdown-toggle' }

  before do
    set_repo(repo)
    login_admin
    select_repository(repo)
  end

  shared_context 'an accession with a top container' do
    let!(:top_container) { create(:top_container, indicator: "Focus Box #{SecureRandom.hex(4)}") }
    let!(:accession) do
      create(:accession,
             title: "Focus Accession #{SecureRandom.hex(4)}",
             instances: [build(:json_instance,
                               sub_container: build(:json_sub_container,
                                                    top_container: { ref: top_container.uri }))])
    end

    before { run_all_indexers }
  end

  def open_manage_top_containers
    find(more_menu_toggle_selector).click
    click_button 'Manage Top Containers'

    within('#accessTopContainersModal') do
      expect(page).to have_css('#bulk_operation_results tbody tr', text: top_container.indicator)
    end
  end

  describe 'accession record toolbar' do
    include_context 'an accession with a top container'

    before { visit "/accessions/#{accession.id}" }

    context 'with the extent calculator opened from the More menu' do
      let(:modal_selector) { '#extentCalculationModal' }

      def open_modal
        find(more_menu_toggle_selector).click
        click_button 'Calculate Extent'
        expect(page).to have_css(modal_selector, visible: :visible)
        wait_for_ajax
      end

      let(:opener_selector) { more_menu_toggle_selector }

      it_behaves_like 'returning focus to the modal opener'
    end

    context 'with the Manage Top Containers modal opened from the More menu' do
      let(:modal_selector) { '#accessTopContainersModal' }

      def open_modal
        open_manage_top_containers
      end

      let(:opener_selector) { more_menu_toggle_selector }

      it_behaves_like 'returning focus to the modal opener'
    end

    context 'with a top container viewed from the Manage Top Containers modal' do
      let(:modal_selector) { '#accessTopContainerSubModal' }

      def open_modal
        open_manage_top_containers
        find('#accessTopContainersModal .inline-tc-view-btn').click
        within(modal_selector) { expect(page).to have_content(top_container.indicator) }
      end

      let(:opener_selector) { '#accessTopContainersModal .inline-tc-view-btn' }

      it_behaves_like 'returning focus to the modal opener'
    end

    context 'when a top container is saved from the Manage Top Containers modal' do
      it 'focuses the Edit button for the saved top container once the list reloads' do
        open_manage_top_containers
        find('#accessTopContainersModal .inline-tc-edit-btn').click

        within('#accessTopContainerSubModal') do
          fill_in 'top_container[indicator]', with: "#{top_container.indicator} updated"
          find("button[type='submit']").click
        end

        expect(page).to have_no_css('#accessTopContainerSubModal')
        within('#accessTopContainersModal') do
          expect(page).to have_css('.alert.alert-success')
        end
        expect(page).to have_css('#accessTopContainersModal .inline-tc-edit-btn', focused: true)
      end
    end

    context 'when a top container edit form has loaded in the Manage Top Containers modal' do
      before do
        open_manage_top_containers
        find('#accessTopContainersModal .inline-tc-edit-btn').click
        within('#accessTopContainerSubModal') do
          expect(page).to have_field('top_container[indicator]')
          find('.modal-header button.close').click
        end
        within('#accessTopContainersModal') { find('.modal-header button.close').click }
        expect(page).to have_no_css('#accessTopContainersModal')
      end

      it 'opens one extent calculation' do
        find(more_menu_toggle_selector).click
        click_button 'Calculate Extent'

        aggregate_failures do
          expect(page).to have_css('#extentCalculationModal', count: 1, visible: :all)
          expect(page).to have_css('#show_calculation_results', count: 1)
        end
      end
    end
  end

  describe 'resource record toolbar' do
    let!(:resource) { create(:resource, title: "Focus Resource #{SecureRandom.hex(4)}") }

    before do
      visit "/resources/#{resource.id}/edit"
      expect(page).to have_selector('h2', visible: :visible, text: "#{resource.title} Resource")
    end

    context 'when the extent calculator creates an extent' do
      it 'focuses the first field of the new extent' do
        find(more_menu_toggle_selector).click
        click_button 'Calculate Extent'
        within('#extentCalculationModal') do
          select 'Cassettes', from: 'extent_extent_type_'
          click_button 'Create Extent'
        end

        aggregate_failures do
          expect(page).to have_no_css('#extentCalculationModal')
          expect(page).to have_css('#resource_extents__1__portion_', focused: true)
        end
      end
    end

    context 'with the date calculator opened from the More menu' do
      let(:modal_selector) { '#dateCalculationModal' }

      def open_modal
        find(more_menu_toggle_selector).click
        click_button 'Calculate Dates'
        expect(page).to have_css(modal_selector, visible: :visible)
      end

      let(:opener_selector) { more_menu_toggle_selector }

      it_behaves_like 'returning focus to the modal opener'

      context 'when dismissed with Escape' do
        it 'leaves the record form unchanged' do
          open_modal
          page.send_keys(:escape)

          expect(page).to have_no_css(modal_selector)
          expect(page).to have_no_css('.record-toolbar.formchanged')
        end
      end
    end

    context 'with a modal opened from the agent linker dropdown' do
      let(:modal_selector) { ".modal[id^='resource_linked_agents_'][id$='_modal']" }
      let(:opener_selector) { '#resource_linked_agents_ .linker-wrapper .dropdown-toggle' }

      def open_linker_dropdown
        click_on 'Agent Links'
        click_on 'Add Agent Link'
        find(opener_selector).click
      end

      context 'when it is the browse modal' do
        def open_modal
          open_linker_dropdown
          find('#resource_linked_agents_ #dropdownMenuAgents .linker-browse-btn').click
          expect(page).to have_css("#{modal_selector} .linker-container", text: 'Filter by text')
        end

        it_behaves_like 'returning focus to the modal opener'
      end

      context 'when it is a create modal opened from the Create submenu' do
        def open_modal
          open_linker_dropdown
          submenu = find('#resource_linked_agents_ #dropdownMenuAgents .dropdown-submenu')
          submenu.hover
          submenu.find('.dropdown-menu .linker-create-btn', text: 'Person').click
          expect(page).to have_css("#{modal_selector} form", visible: :visible)
        end

        it_behaves_like 'returning focus to the modal opener'
      end
    end

    context 'with a linker browse modal opened from a linker inside the Merge menu' do
      let(:modal_selector) { '#merge_ref__modal' }
      let(:opener_selector) { '.merge-form .linker-wrapper .dropdown-toggle' }

      def open_modal
        find('.merge-action').click
        find(opener_selector).click
        find('.merge-form .linker-browse-btn').click
        expect(page).to have_css("#{modal_selector} .linker-container", visible: :visible)
      end

      it_behaves_like 'returning focus to the modal opener'
    end
  end

  describe 'top container bulk operations' do
    let!(:top_container) { create(:top_container, indicator: "Bulk Focus #{SecureRandom.hex(4)}") }
    let(:modal_selector) { '#bulkArchivalObjectUpdaterModal' }
    let(:opener_selector) { '.record-toolbar.bulk-operation-toolbar .dropdown-toggle' }

    before do
      run_all_indexers
      visit '/top_containers'
      fill_in id: 'q', with: top_container.indicator
      click_button 'Search'
      expect(page).to have_selector('#bulk_operation_results tbody tr', count: 1)
      find('#bulk_operation_results tbody tr:first-child td:first-child input').click
    end

    def open_modal
      bulk_operations_toggle.click
      find(id: 'bulkActionUpdateIlsHolding').click
      expect(page).to have_css(modal_selector, visible: :visible)
    end

    def bulk_operations_toggle
      first(opener_selector)
    end

    it_behaves_like 'returning focus to the modal opener'
  end
end
