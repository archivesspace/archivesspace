# frozen_string_literal: true

require 'spec_helper'
require 'rails_helper'

describe 'Sticky record toolbar', js: true do
  let(:now) { Time.now.to_i }
  let(:title) { "Sticky toolbar #{now}" }

  before(:all) do
    @repo = create(:repo, repo_code: "sticky_toolbar_#{Time.now.to_i}_#{SecureRandom.hex(2)}")
  end

  before(:each) do
    set_repo(@repo)
    login_admin_and_select_repository(@repo)
    page.current_window.resize_to(1200, 600)
  end

  after(:each) { page.current_window.resize_to(1400, 1000) }

  let(:accession) { create(:accession, title: title) }
  let(:resource) { create(:resource, title: title) }
  let(:archival_object) do
    create(:archival_object, title: title, resource: { ref: resource.uri })
  end
  let(:digital_object) { create(:digital_object, title: title) }
  let(:digital_object_component) do
    create(:digital_object_component, title: title, digital_object: { ref: digital_object.uri })
  end

  def toolbar_rect(selector = '.sticky-record-toolbar')
    page.evaluate_script(<<~JS)
      (() => {
        const r = document.querySelector('#{selector}').getBoundingClientRect();
        return { top: r.top, bottom: r.bottom };
      })()
    JS
  end

  def scroll_to_y(y)
    page.execute_script('window.scrollTo(0, arguments[0])', y)
  end

  def scroll_past_heading
    scroll_to_y(1500)
  end

  def sticky_title_selector
    '.sticky-record-toolbar.is-stuck .sticky-record-toolbar__title'
  end

  {
    'accession' => -> { "/accessions/#{accession.id}/edit" },
    'resource' => -> { "/resources/#{resource.id}/edit" },
    'archival object' => -> { "/resources/#{resource.id}/edit#tree::archival_object_#{archival_object.id}" },
    'digital object' => -> { "/digital_objects/#{digital_object.id}/edit" },
    'digital object component' => -> { "/digital_objects/#{digital_object.id}/edit#tree::digital_object_component_#{digital_object_component.id}" }
  }.each do |label, path|
    describe "on the #{label} edit page" do
      before do
        visit instance_exec(&path)
        expect(page).to have_css('.sticky-record-toolbar h2, .record-pane h2', text: title)
        wait_for_ajax
      end

      it 'pins the toolbar to the top of the viewport on scroll' do
        scroll_past_heading
        expect(page).to have_css('.sticky-record-toolbar')
        expect(toolbar_rect['top']).to eq(0)
      end

      it 'shows the sticky record title only once the heading has scrolled out of view' do
        expect(page).not_to have_css(sticky_title_selector)

        scroll_past_heading
        expect(page).to have_css(sticky_title_selector, text: title)

        scroll_to_y(0)
        expect(page).not_to have_css(sticky_title_selector)
      end

      it 'offers Save and Cancel in the toolbar and keeps the sticky record title hidden from assistive tech' do
        sticky_title = find('.sticky-record-toolbar__title', visible: :all)
        aggregate_failures do
          within('.record-toolbar') do
            expect(page).to have_button('Save')
            expect(page).to have_link('Cancel')
          end
          expect(page).not_to have_css('.record-pane .form-actions')
          expect(sticky_title['aria-hidden']).to eq('true')
          expect(sticky_title).not_to have_css('[id]', visible: :all)
          expect(page).to have_css('.record-pane h2', count: 1)
        end
      end
    end
  end

  describe 'on the resource edit page' do
    before do
      visit "/resources/#{resource.id}/edit"
      expect(page).to have_css('.record-pane h2', text: title)
      wait_for_ajax
    end

    context 'with unsaved changes' do
      before do
        fill_in 'resource_title_', with: "#{title} edited"
        expect(page).to have_css('#record-toolbar-alert', visible: true)
      end

      it 'keeps the sticky record title below the alert' do
        scroll_past_heading
        expect(page).to have_css(sticky_title_selector)

        alert = toolbar_rect('#record-toolbar-alert')
        sticky_title = toolbar_rect('.sticky-record-toolbar__title')
        expect(sticky_title['top']).to be >= alert['bottom'] - 1
      end
    end

    context 'when the window is resized' do
      it 'wraps the toolbar instead of widening the page, with the sticky record title flush under it' do
        page.current_window.resize_to(900, 600)
        save_button = toolbar_rect('.record-toolbar button[type=submit]')
        toolbar = toolbar_rect('.record-toolbar')

        aggregate_failures do
          expect(toolbar['bottom'] - toolbar['top']).to be > (save_button['bottom'] - save_button['top']) * 1.5
          expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
        end

        scroll_past_heading
        expect(page).to have_css(sticky_title_selector)
        sticky_title = toolbar_rect('.sticky-record-toolbar__title')
        toolbar = toolbar_rect('.record-toolbar')
        expect((sticky_title['top'] - toolbar['bottom']).abs).to be <= 1
      end

      it 'still shows the sticky record title at the right scroll point' do
        page.current_window.resize_to(800, 600)
        page.current_window.resize_to(1200, 600)
        scroll_past_heading
        expect(page).to have_css(sticky_title_selector)
        scroll_to_y(0)
        expect(page).not_to have_css(sticky_title_selector)
      end

      it 'leaves the toolbar as it was below the tablet breakpoint' do
        page.current_window.resize_to(700, 600)
        scroll_past_heading
        aggregate_failures do
          styles = page.evaluate_script(<<~JS)
            (() => ({
              position: getComputedStyle(document.querySelector('.sticky-record-toolbar')).position,
              flexWrap: getComputedStyle(document.querySelector('.record-toolbar')).flexWrap
            }))()
          JS
          expect(styles['position']).not_to eq('sticky')
          expect(styles['flexWrap']).to eq('nowrap')
          expect(page).not_to have_css('.sticky-record-toolbar__title')
        end
      end
    end

    context 'when the heading starts below the bottom of the window' do
      it 'shows the sticky record title after a jump straight past it' do
        page.current_window.resize_to(1200, 400)
        heading_top = page.evaluate_script("document.querySelector('.record-pane h2').getBoundingClientRect().top")
        expect(heading_top).to be > page.evaluate_script('window.innerHeight')

        scroll_past_heading
        expect(page).to have_css(sticky_title_selector)
      end
    end

    context 'when jumping to a sidebar anchor' do
      it 'lands below the toolbar and sticky record title, and highlights that section in the sidebar' do
        scroll_to_y(0)
        link = first('#archivesSpaceSidebar a[href^="#"]:not([href="#"])', minimum: 0) ||
               all('#archivesSpaceSidebar a[href^="#"]').last
        skip 'no sidebar anchor available' unless link
        anchor = link[:href][/#.+/]
        link.click

        sticky = toolbar_rect('.sticky-record-toolbar')
        target = page.evaluate_script(
          "document.querySelector('#{anchor}').getBoundingClientRect().top"
        )
        expect(target).to be >= sticky['bottom'] - 1
        expect(page).to have_css("#archivesSpaceSidebar a.active[href='#{anchor}']")
      end
    end
  end

  describe 'on the accession edit page' do
    before do
      visit "/accessions/#{accession.id}"
      click_on 'Edit'
      expect(page).to have_css('.record-pane h2', text: title)
    end

    it 'saves from the toolbar' do
      fill_in 'accession_title_', with: "#{title} saved"
      within('.record-toolbar') { click_button 'Save' }
      expect(page).to have_css('h2', text: "#{title} saved")
    end

    it 'cancels from the toolbar without an unsaved-changes prompt' do
      fill_in 'accession_title_', with: "#{title} discarded"
      within('.record-toolbar') { click_on 'Cancel' }
      expect(page).to have_current_path("/accessions/#{accession.id}")
      expect(page).to have_css('h2', text: title)
    end
  end

  describe 'form messages on a tree record' do
    before do
      visit "/resources/#{resource.id}/edit"
      wait_for_tree_loaded
    end

    def announcer
      '#as-announcer-polite'
    end

    context 'after saving from further down the page' do
      before do
        fill_in 'resource_title_', with: "#{title} saved"
        scroll_past_heading
        within('.record-toolbar') { click_button 'Save' }
        expect(page).to have_css('.form-messages .alert-success')
      end

      it 'stays scrolled down and pins the message directly below the sticky record title' do
        expect(page).to have_css(sticky_title_selector)

        sticky_title = toolbar_rect('.sticky-record-toolbar__title')
        alert = toolbar_rect('.form-messages .alert-success')
        expect(alert['top']).to be_within(2).of(sticky_title['bottom'])
      end

      it 'announces the message to screen readers' do
        expect(page).to have_css(announcer, text: "#{title} saved", visible: :all)
      end

      it 'stays dismissable' do
        within('.form-messages .alert-success') { find('.hide-alert').click }
        expect(page).not_to have_css('.form-messages .alert-success')
      end
    end

    context 'after a failed save, choosing a combobox option with the mouse' do
      let(:language) { '#resource_lang_materials__0__language_and_script__language_' }

      it 'keeps the clicked option although the form becomes dirty mid-click' do
        find(language).ancestor('.combobox-container').find('.dropdown-toggle').click
        within('.record-toolbar') { click_button 'Save' }
        expect(page).to have_css('.form-messages .alert-danger')

        page.execute_script("document.querySelector(arguments[0]).scrollIntoView({ block: 'center' })", language)
        expect(page).to have_css(sticky_title_selector)

        input = find(language)
        input.click
        input.send_keys('eng')
        find('ul.typeahead li[data-value="English"]').click

        aggregate_failures do
          expect(input.value).to eq('English')
          expect(page).to have_css('#record-toolbar-alert', visible: true)
        end
      end
    end

    context 'after a save with several validation errors' do
      before do
        fill_in 'resource_title_', with: ''
        fill_in 'resource_id_0_', with: ''
        within('.record-toolbar') { click_button 'Save' }
        expect(page).to have_css('.form-messages .alert-danger')
      end

      it 'lists every error in the sticky area' do
        scroll_past_heading
        within('.form-messages .alert-danger') do
          expect(page).to have_text('Title - Property is required')
          expect(page).to have_text('Identifier - Property is required')
        end

        sticky_title = toolbar_rect('.sticky-record-toolbar__title')
        alert = toolbar_rect('.form-messages .alert-danger')
        expect(alert['top']).to be_within(2).of(sticky_title['bottom'])
      end

      it 'scrolls to a field from its error without hiding it behind the sticky area' do
        scroll_past_heading
        find('.form-messages .error', text: 'Title - Property is required').click
        using_wait_time(5) { expect(page).to have_css('#resource_title_:focus') }

        alert = toolbar_rect('.form-messages .alert-danger')
        field = toolbar_rect('#resource_title_')
        expect(field['top']).to be >= alert['bottom'] - 1
      end

      it 'announces only the summary to screen readers' do
        expect(page).to have_css(announcer, text: /\A\d+ errors\z/, visible: :all)
      end
    end
  end

  describe 'on new record pages' do
    it 'keeps the bottom Save and Cancel buttons' do
      visit '/accessions/new'
      expect(page).to have_css('.form-actions .btn-cancel')
      expect(page).to have_css('.form-actions button[type=submit]')
    end
  end

  describe 'after switching tree nodes' do
    it 'refreshes a single sticky record title with the new title' do
      archival_object
      visit "/resources/#{resource.id}/edit"
      wait_for_tree_loaded

      page.execute_script("window.location.hash = 'tree::archival_object_#{archival_object.id}'")
      wait_for_tree_current_node(archival_object.uri)
      expect(page).to have_css('.record-pane h2', text: archival_object.title)

      page.document.synchronize do
        scroll_past_heading
        unless page.has_css?(sticky_title_selector, text: archival_object.title, wait: 1)
          raise Capybara::ElementNotFound, 'sticky record title not shown after scrolling'
        end
      end
      expect(page).to have_css('.sticky-record-toolbar__title', count: 1, visible: :all)
    end
  end
end
