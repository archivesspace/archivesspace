# frozen_string_literal: true

require 'spec_helper'
require 'rails_helper'
require 'csv'

describe 'Resources', js: true do
  include EmbeddedSearchHeadingHelpers

  before(:all) do
    @repository = create(:repo, repo_code: "resources_test_#{Time.now.to_i}")
    set_repo @repository
    @user = create_user(@repository => ['repository-managers'])
  end

  before(:each) do
    login_user_and_select_repository(@user, @repository)
    visit '/'
  end

  describe 'accessibility' do
    before(:each) do
      login_admin_and_select_repository(@repository)
    end

    let(:resource) { create(:resource, title: "Resource Title #{Time.now.to_i}") }

    it 'exposes the sidebar as page navigation without tab semantics' do
      visit "resources/#{resource.id}"
      wait_for_ajax

      within "nav#archivesSpaceSidebar[aria-label='#{I18n.t('sidebar.aria_label')}']" do
        nav_list = find "ul.as-nav-list"

        expect(nav_list).to have_no_xpath "self::ul[@role='tablist']"
        expect(nav_list).to have_no_xpath "li[@role='tab']"
        expect(nav_list).to have_no_xpath "li[@aria-selected]"

        find("li.sidebar-entry-resource_extents_ a").click
        expect(nav_list).to have_css("a.nav-link[href='#resource_extents_']")

        find("li.sidebar-entry-resource_dates_ a").click
        expect(nav_list).to have_css("a.nav-link[href='#resource_dates_']")
      end
    end

    context 'Datepicker' do
      it 'supports accessibility' do
        visit "/resources/#{resource.id}/edit#tree::resource_#{resource.id}"
        wait_for_ajax

        aggregate_failures 'opens via keyboard' do
          expect(page).not_to have_css ".datepicker"

          datepicker_toggle = find "input#resource_dates__0__begin_.date-field.initialised + .input-group-append button"
          datepicker_toggle.native.send_keys(:return)

          expect(page).to have_css ".datepicker"
        end

        within ".datepicker" do
          prev_th = find ".datepicker-days thead > tr > th.prev"
          next_th = find ".datepicker-days thead > tr > th.next"

          aggregate_failures 'has aria attributes on datepicker advance buttons' do
            expect(prev_th).to have_xpath "self::th[@role='button'][@aria-label='Previous']"
            expect(next_th).to have_xpath "self::th[@role='button'][@aria-label='Next']"
          end

          aggregate_failures 'has role=button on datepicker day, month and year selectors' do
            current_day = find "td.day.active"
            expect(current_day).to have_xpath "self::td[@role='button']"

            selection_bar = find ".datepicker-switch"
            selection_bar.click

            current_month = find "span.month.active"
            expect(current_month).to have_xpath "self::span[@role='button']"

            selection_bar = find ".datepicker-switch"
            selection_bar.click

            current_year = find "span.year.active"
            expect(current_year).to have_xpath "self::span[@role='button']"
          end
        end
      end
    end

    context "resource toolbar" do
      # 519098
      it "supports accessibility" do
        visit "resources/#{resource.id}"
        wait_for_ajax

        expect(page).to have_css "div.record-toolbar"

        aggregate_failures 'toolbar is axe_clean' do
          expect(page).to be_axe_clean.within '.record-toolbar'
        end

        aggregate_failures 'does not have any <a> tags without a @href attributes' do
          expect(page).to have_no_xpath("//a[not(@href)]")
        end

        # 519100, #519357
        aggregate_failures "supports aria-expanded for event and merge dropdowns" do
          within "div.record-toolbar" do
            [
              "#add-event-dropdown button.add-event-action",
              "#merge-dropdown button.merge-action",
              "#transfer-dropdown button.transfer-action"
            ].each do |css|
              expect(page).to have_css("#{css}[aria-expanded='false']")
              find(css).click
              expect(page).to have_css("#{css}[aria-expanded='true']")
              find(css).click
              expect(page).to have_css("#{css}[aria-expanded='false']")
            end

            # #merge-dropdown a.dropdown-toggle is inside the merge menu, so we need to drop that down first so the target element is visible
            find("#merge-dropdown button.merge-action").click
            dropdown_ctrl = find("#merge-dropdown #form_merge .dropdown-toggle")
            expect(dropdown_ctrl).to have_xpath("self::*[@aria-expanded='false']")
            dropdown_ctrl.click
            expect(dropdown_ctrl).to have_xpath("self::*[@aria-expanded='true']")
            dropdown_ctrl.click
            expect(dropdown_ctrl).to have_xpath("self::*[@aria-expanded='false']")
          end
        end
      end

      # 519344
      it "has visual labels for add event dropdown" do
        visit "resources/#{resource.id}"
        wait_for_ajax

        expect(page).to have_selector("#add-event-dropdown", visible: true)

        within "#add-event-dropdown" do
          find("button.add-event-action").click
          expect(page).to have_xpath("//select[@id='add_event_event_type']")
          expect(page).not_to have_css("label.sr-only")
          expect(page).to have_xpath("//label[@for='add_event_event_type']")
          expect(page).not_to have_css("select#add_event_event_type[aria-labelledby]")
        end
      end

      # 519396
      it "sets role as none for ul element in merge dropdown" do
        visit "resources/#{resource.id}"
        wait_for_ajax

        expect(page).to have_selector('#merge-dropdown', visible: true)

        within "#merge-dropdown" do
          find(" button.merge-action").click
          expect(page).to have_css("ul[role='none']")
        end
      end

      # # 519396
      it "sets role as none for ul element in transfer dropdown" do
        visit "resources/#{resource.id}"
        wait_for_ajax

        expect(page).to have_selector('#transfer-dropdown', visible: true)

        within "#transfer-dropdown" do
          find("button.transfer-action").click
          expect(page).to have_css("ul[role='none']")
        end
      end

      it "has role and aria attributes for the merge dropdown combobox" do
        visit "resources/#{resource.id}"
        second_resource = create(:resource, title: "Resource 2 Title #{Time.now.to_i}")
        run_index_round
        wait_for_ajax

        expect(page).to have_selector('div#merge-dropdown', visible: true)

        within "div#merge-dropdown" do
          find("button.merge-action").click
          expect(page).to have_css("ul.merge-form")
          expect(page).to have_css("div[role='combobox'][aria-expanded='false']")
          expect(page).to have_css("input[role='searchbox'][type='text'][aria-multiline='false']")
          find("input[role='searchbox'][type='text']").fill_in with: second_resource.title
          expect(page).to have_css("div[role='combobox'][aria-expanded='true']")
          expect(page).to have_css("div[role='combobox'] ul[role='listbox']")
          expect(page).to have_css("input[role='searchbox'][aria-controls='merge_ref__listbox']")
        end
      end

      # 519346
      # it "conveys purpose of the control through programmatic label" do
      # end

      # 519349
      # it "has acceptable color contrast in dropdowns" do
      # end

      # 519350
      # see https://www.w3.org/TR/wai-aria-1.1/#combobox
      # also see: https://github.com/archivesspace/archivesspace/commit/9bcb1a8884c2a9f8d4d82a67b114b016fa3d0c2c
    end

    describe "color contrast" do
      # 518792, 520876, 522397, 519342, 522396, 519349
      # TODO: xit "has acceptable color contrast in placeholders" do
        # untestable: axe testing gem is not capable of choosing colors in CSS
      # end

      # 519486, #519494
      # TODO: fix the colors to achieve acceptable contrast
      xit "has acceptable color contrast in the datepicker" do
        visit "resources/#{resource.id}/edit"
        wait_for_ajax

        datepicker_toggle = find "input#resource_dates__0__begin_.date-field.initialised + .input-group-append button"
        datepicker_toggle.click
        wait_for_ajax

        expect(page).to be_axe_clean.checking_only :'color-contrast'
      end

      # 521639, 521325, 523750, 519045, 518914, 523671, 520640, 519498, 523670
      it "has acceptable color contrast for active menu dropdowns" do
        visit "resources/#{resource.id}/edit"
        wait_for_ajax

        expect(page).to have_selector('.sidebar-entry-resource_linked_agents_', visible: true)

        find(".sidebar-entry-resource_linked_agents_ a").click
        within "#resource_linked_agents_" do
          click_button "Add Agent Link"
          agent_subrecords = find_all("li.linked_agent_initialised")
          within agent_subrecords.last do
            dropdown_button = find(".linker-wrapper .input-group-append > .dropdown-toggle")
            dropdown_button.click
            expect(page).to be_axe_clean.checking_only :'color-contrast'
          end
        end
      end

      # 523686, 523750, 523684,523683
      it "has acceptable color contrast in the linkers" do
        agent = create(:agent_person)
        run_index_round

        visit "resources/#{resource.id}/edit"
        wait_for_ajax

        expect(page).to have_selector('.sidebar-entry-resource_linked_agents_', visible: true)

        find(".sidebar-entry-resource_linked_agents_ a").click
        within "#resource_linked_agents_" do
          click_button "Add Agent Link"
          expect(page).to have_content 'Make Primary'
          agent_subrecords = find_all("li.linked_agent_initialised")
          within agent_subrecords.last do
            field = find("input[role='searchbox']")
            field.send_keys agent.names.first['primary_name']
            within "ul[role='listbox']" do
              expect(page).to be_axe_clean.checking_only :'color-contrast'
            end
          end
        end
      end

      # 523681
      it "has acceptable color contrast for active textarea and input boxes" do
        visit "resources/#{resource.id}/edit"
        wait_for_ajax

        date_field = find "textarea#resource_repository_processing_note_"
        date_field.click

        expect(page).to be_axe_clean.checking_only :'color-contrast'
      end

      # 518955, 519449, 521318, 523762, 518915, 522650, 519400, 522670
      # 523750, 523751, 519035, 523540, 523680, 522581, 519418, 523679
      # TODO:
      # it "has acceptable color contrast for tree expand/collapse button, drag & drop image, form element borders and required field indicators" do
      # end
    end
  end

  it 'can duplicate a resource from another resource with all the archival objects' do
    login_admin_and_select_repository(@repository)

    now = Time.now.to_i
    resource = create(:resource, title: "Resource Title #{now}")
    (0...10).map do |index|
      create(
        :archival_object,
        title: "Archival Object Title #{index} #{now}",
        resource: { 'ref' => resource.uri }
      )
    end

    visit "resources/#{resource.id}/edit"

    expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

    click_on 'Duplicate Resource'
    within '#confirmChangesModal' do
      click_on 'Duplicate Resource'
    end

    expect(page).to have_selector('h2', visible: true, text: 'resource_duplicate_job')

    job_status = ''
    while job_status != 'completed'
      sleep 5
      visit current_url

      element = find('#job_status')
      job_status = element['data-current-status']
    end

    element = find('.job-status.form-group')
    expect(element).to have_text 'Status'
    expect(element).to have_text 'Completed'

    element = find('#generated_uris')
    expect(element).to have_text 'New & Modified Records'

    links = all('#jobRecordsSpool .subrecord-form-fields a')
    expect(links.length).to eq 1
    expect(links[0].text).to eq "[Duplicated] #{resource.title}"

    click_on "[Duplicated] #{resource.title}"

    click_on 'Edit'

    expect(page).to have_selector('h2', visible: true, text: "[Duplicated] #{resource.title} Resource")

    expect(find('#resource_title_').value).to eq "[Duplicated] #{resource.title}"
    expect(find('#resource_id_0_').value).to eq "[Duplicated] #{resource.id_0}"
    expect(find('#resource_id_1_').value).to eq "#{resource.id_1}"
    expect(find('#resource_id_2_').value).to eq "#{resource.id_2}"
    expect(find('#resource_id_3_').value).to eq "#{resource.id_3}"

    # Archival Objects
    elements = all('.node:not(.root)')
    expect(elements.length).to eq 10
  end

  it 'can spawn a resource from an existing accession' do
    now = Time.now.to_i
    accession = create(:accession, title: "Accession Title #{now}", condition_description: 'condition_description')

    visit "accessions/#{accession.id}"

    expect(page).to have_selector('h2', visible: true, text: "#{accession.title} Accession")

    click_on 'Spawn'
    click_on 'Resource'

    expect(page).to have_text "A new Resource has been spawned from Accession Accession Title #{now}. This record is unsaved. You must click Save for the record to be created in the system."

    fill_in 'resource_id_0_', with: '1'
    fill_in 'resource_id_1_', with: '2'
    fill_in 'resource_id_2_', with: '3'
    fill_in 'resource_id_3_', with: '4'

    select 'Collection', from: 'Level of Description'

    expect(page).to have_css('#resource_lang_materials__0__language_and_script__language_.initialised')

    element = find('#resource_finding_aid_language_')
    element.click
    element.send_keys('ENG')
    element.send_keys(:tab)

    element = find('#resource_finding_aid_script_')
    element.click
    element.send_keys('Latin')
    element.send_keys(:tab)

    # no collection management
    expect(page).to_not have_css("#resource_collection_management__cataloged_note_")

    # condition and content descriptions have come across as notes fields
    notes_toggle = all('#resource_notes_ .collapse-subrecord-toggle')
    notes_toggle[0].click

    page.execute_script("$('#resource_notes__0__subnotes__0__content_').data('CodeMirror').toTextArea()")
    element = find('#resource_notes__0__subnotes__0__content_.initialised', visible: false)
    expect(element.value).to eq(accession.content_description)

    notes_toggle[1].click

    expect(page).to have_selector('#resource_notes__1__content__0_', text: accession.condition_description)

    select 'Single', from: 'resource_dates__0__date_type_'
    wait_for_ajax
    fill_in 'resource_dates__0__begin_', with: '1978'
    fill_in 'resource_extents__0__number_', with: '10'
    select 'Cassettes', from: 'resource_extents__0__extent_type_'

    # Click on save
    find('button', text: 'Save Resource', match: :first).click

    expect(page).to have_text "Resource #{accession.title} created"

    expect(find('#resource_dates__0__date_type_').value).to eq('single')
    expect(find('#resource_dates__0__begin_').value).to eq('1978')
    expect(find('#resource_extents__0__number_').value).to eq('10')
    expect(find('#resource_extents__0__extent_type_').value).to eq('cassettes')
  end

  it 'reports errors and warnings when creating an invalid Resource' do
    click_on 'Create'
    click_on 'Resource'

    element = find('#resource_title_')
    element.fill_in with: ''

    # Click on save
    find('button', text: 'Save Resource', match: :first).click

    within '#form_messages' do
      messages = [
        'Number - Property is required but was missing',
        'Type - Property is required but was missing',
        'Title - Property is required but was missing',
        'Identifier - Property is required but was missing',
        'Level of Description - Property is required but was missing',
        'Language of Description - Property is required but was missing',
        'Script of Description - Property is required but was missing'
      ]

      element = find('.alert.alert-danger.with-hide-alert')
      messages.each do |message|
        expect(element).to have_text message
      end
    end

    expect(page).to have_css '.identifier-fields.has-error'
  end

  it 'prepopulates the top container modal with search for current resource when linking on the resource edit page' do
    # Create top containers
    now = Time.now.to_i
    resource = create(:resource, title: "Resource Title #{now}")
    location = create(:location)
    container_location = build(:container_location, ref: location.uri)
    container = create(:top_container, indicator: "Container #{now}", container_locations: [container_location])
    run_all_indexers

    visit "resources/#{resource.id}/edit"

    expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

    click_on 'Add Container Instance'

    select 'Text', from: 'resource_instances__0__instance_type_'

    element = find('#resource_instances__0__container_')
    within element do
      find('button.dropdown-toggle[aria-label="Link to top container"]').click
      click_on 'Browse'
    end

    within '#resource_instances__0__sub_container__top_container__ref__modal' do
      expect(page).to have_text 'Browse Top Containers'
      element = find("#_repositories_#{@repository.id}_resources_#{resource.id}")
      expect(element).to have_text resource.title
      expect(element).to have_css '.token-input-delete-token'

      wait_for_ajax

      find('.token-input-delete-token').click
      fill_in 'Keyword', with: '*'
      click_on 'Search'

      wait_for_ajax

      expect(page).to have_xpath("//tr[contains(., '#{container.indicator}')]")

      within(:xpath, "//tr[contains(., '#{container.indicator}')]") do
        find('input').click
      end

      click_on 'Link'
    end

    # Click on save
    find('button', text: 'Save Resource', match: :first).click

    expect(page).to have_text "Resource #{resource.title} updated"

    run_periodic_index

    within '#resource_instances__0__container_' do
      find('[aria-label="Link to top container"]').click
      click_on 'Browse'
    end

    within '#resource_instances__0__sub_container__top_container__ref__modal' do
      elements = all('tr')
      expect(elements.length).to eq(2)
    end
  end

  it 'can add a rights statement with linked agent to a Resource' do
    now = Time.now.to_i
    resource = create(:resource, title: "Resource Title #{now}")
    agent = create(:agent_person)
    run_index_round

    visit "resources/#{resource.id}/edit"

    expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

    click_on 'Add Rights Statement'

    wait_for_ajax

    select 'Copyright', from: 'resource_rights_statements__0__rights_type_'
    select 'Copyrighted', from: 'resource_rights_statements__0__status_'
    fill_in 'resource_rights_statements__0__start_date_', with: '2012-01-01'

    element = find('#resource_rights_statements__0__jurisdiction_')
    element.click
    element.send_keys('AU')
    element.send_keys(:tab)

    within '#resource_rights_statements_' do
      click_on 'Add Agent Link'
      expect(page).not_to have_content 'Make Primary'
    end

    element = find('#token-input-resource_rights_statements__0__linked_agents__0__ref_')
    element.fill_in with: agent.names.first['primary_name']

    wait_for_ajax

    dropdown_items = all('li.token-input-dropdown-item2')
    dropdown_items.first.click

    # Click on save
    find('button', text: 'Save Resource', match: :first).click

    expect(page).to have_text "Resource #{resource.title} updated"

    find_link(resource.title, match: :first).click

    expect(page).to have_css '#resource_rights_statements_'
    find('#resource_rights_statements_ .accordion-toggle').click

    wait_for_ajax

    expect(page).to have_css '#rights_statement_0'
    expect(page).to have_css '#rights_statement_0_linked_agents'
  end

  it 'can create a resource' do
    now = Time.now.to_i

    click_on 'Create'
    click_on 'Resource'
    fill_in 'resource_title_', with: "Resource Title #{now}"
    fill_in 'resource_id_0_', with: "1 #{now}"
    fill_in 'resource_id_1_', with: "2 #{now}"
    fill_in 'resource_id_2_', with: "3 #{now}"
    fill_in 'resource_id_3_', with: "4 #{now}"

    element = find('#resource_lang_materials__0__language_and_script__language_')
    element.click
    element.send_keys('AU')
    element.send_keys(:tab)

    element = find('#resource_finding_aid_language_')
    element.click
    element.send_keys('ENG')
    element.send_keys(:tab)

    element = find('#resource_finding_aid_script_')
    element.click
    element.send_keys('Latin')
    element.send_keys(:tab)

    select 'Single', from: 'resource_dates__0__date_type_'
    wait_for_ajax
    fill_in 'resource_dates__0__begin_', with: '1978'
    select 'Collection', from: 'resource_level_'
    fill_in 'resource_extents__0__number_', with: '10'
    select 'Cassettes', from: 'resource_extents__0__extent_type_'

    # Click on save
    find('button', text: 'Save Resource', match: :first).click

    expect(page).to have_text "Resource Resource Title #{now} created"

    element = find('#tree-container')
    expect(element).to have_text "Resource Title #{now}"
  end

  it 'reports warnings when updating a Resource with invalid data' do
    now = Time.now.to_i
    resource = create(:resource, title: "Resource Title #{now}")

    visit "resources/#{resource.id}/edit"

    expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

    fill_in 'resource_title_', with: ''

    # Click on save
    find('button', text: 'Save Resource', match: :first).click

    within '#form_messages' do
      expect(page).to have_selector('.alert.alert-danger.with-hide-alert', visible: true, text: 'Title - Property is required but was missing')
    end
  end

  it 'keeps search results links out of the related accessions and assessments headings' do
    accession = create(:accession)
    resource = create(:resource, related_accessions: [{ 'ref' => accession.uri }])

    visit "resources/#{resource.id}"

    expect_embedded_search_heading('resource_related_accessions_', heading: 'Related Accessions')
    expect_embedded_search_heading('linked_assessments', heading: 'Assessments')
  end

  it 'keeps a linked accession token when a save fails validation' do
    now = Time.now.to_i
    accession = create(:accession, title: "Linked Accession #{now}")
    resource = create(
      :resource,
      title: "Resource Title #{now}",
      related_accessions: [{ 'ref' => accession.uri }]
    )

    visit "resources/#{resource.id}/edit"
    expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

    within '#resource_related_accessions_' do
      expect(page).to have_css('.token-input-token', text: "Linked Accession #{now}")
    end

    fill_in 'resource_title_', with: ''
    find('button', text: 'Save Resource', match: :first).click

    within '#form_messages' do
      expect(page).to have_selector(
        '.alert.alert-danger.with-hide-alert',
        visible: true,
        text: 'Title - Property is required but was missing'
      )
    end

    within '#resource_related_accessions_' do
      expect(page).to have_css('.token-input-token', text: "Linked Accession #{now}")
    end
  end

  it 'reports errors if adding an empty child to a Resource' do
    now = Time.now.to_i
    resource = create(:resource, title: "Resource Title #{now}")

    visit "resources/#{resource.id}/edit"

    expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

    click_on 'Add Child'

    find('#createPlusOne').click

    within '#form_messages' do
      expect(page).to have_selector('.alert.alert-danger.with-hide-alert', visible: true, text: 'Level of Description - Property is required but was missing')
    end
  end

  it 'reports error if title is empty and no date is provided' do
    now = Time.now.to_i
    resource = create(:resource, title: "Resource Title #{now}")

    visit "resources/#{resource.id}/edit"

    expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

    click_on 'Add Child'

    select 'Item', from: 'archival_object_level_'

    find('#createPlusOne').click

    within '#form_messages' do
      element = find('.alert.alert-danger.with-hide-alert', visible: true)
      expect(element).to have_text 'Dates - one or more required (or enter a Title)'
      expect(element).to have_text 'Title - must not be an empty string (or enter a Date)'
    end
  end

  it 'can edit a Resource, add a second Extent, then remove it' do
    now = Time.now.to_i
    resource = create(:resource, title: "Resource Title #{now}")

    visit "resources/#{resource.id}/edit"

    expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

    within '#resource_extents_' do
      click_on 'Add Extent'
      wait_for_ajax

      fill_in 'resource_extents__1__number_', with: '5'
      select 'Volumes', from: 'resource_extents__1__extent_type_'
    end

    # Click on save
    find('button', text: 'Save Resource', match: :first).click

    expect(page).to have_text "Resource #{resource.title} updated"

    click_on 'Close Record'

    elements = all('#resource_extents_ .panel-heading')
    expect(elements.length).to eq 2

    click_on 'Edit'

    within '#resource_extents_' do
      elements = all('#resource_extents_ .subrecord-form-remove')
      expect(elements.length).to eq 2

      elements[1].click
      within '.subrecord-form-removal-confirmation' do
        click_button 'Confirm Removal'
      end
    end

    # Click on save
    find('button', text: 'Save Resource', match: :first).click

    click_on 'Close Record'

    elements = all('#resource_extents_ .panel-heading')
    expect(elements.length).to eq 1
  end

  it 'can apply and remove filters when browsing for linked agents in the linker modal' do
    now = Time.now.to_i
    resource = create(:resource, title: "Resource Title #{now}")
    create(:agent_person)
    create(:agent_corporate_entity)

    visit "resources/#{resource.id}/edit"
    expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

    click_on 'Agent Links'
    click_on 'Add Agent Link'

    find('#resource_linked_agents_ .linker-wrapper .dropdown-toggle').click
    find('#resource_linked_agents_ #dropdownMenuAgents .linker-browse-btn').click

    element = find('.linker-container')
    expect(element).to have_text 'Filter by text'

    click_on 'Corporate Entity'
    element = find('.linker-container')
    expect(element).to have_text 'Filtered By'
    expect(page).to have_css '.linker-container .glyphicon-remove'
    find('.linker-container .glyphicon-remove').click
    expect(page).to_not have_css '.linker-container .glyphicon-remove'
  end

  it 'adds the result for calculate extent to the correct subrecord' do
    now = Time.now.to_i
    resource = create(:resource, title: "Resource Title #{now}")
    visit "resources/#{resource.id}/edit"

    expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

    click_on 'Add Deaccession'

    select 'Deaccession', from: 'resource_deaccessions__0__date__label_'
    fill_in 'resource_deaccessions__0__description_', with: "Deaccession description #{now}"
    select 'Single', from: 'resource_deaccessions__0__date__date_type_'
    fill_in 'resource_deaccessions__0__date__begin_', with: '2012-05-14'

    within '#resource_deaccessions_' do
      click_on 'Add Extent'
    end

    fill_in 'resource_deaccessions__0__extents__0__number_', with: '4'

    select 'Cassettes', from: 'resource_deaccessions__0__extents__0__extent_type_'

    # Click on save
    find('button', text: 'Save Resource', match: :first).click
    expect(page).to have_text "Resource Resource Title #{now} updated"

    find('#other-dropdown').click
    click_on 'Calculate Extent'

    within '#extentCalculationModal' do
      within '#form_extent' do
        select 'Whole', from: 'extent_portion_'
        fill_in 'extent_number_', with: '1'
        select 'Cassettes', from: 'extent_extent_type_'
      end

      click_on 'Create Extent'
    end

    element = find('#resource_extents_')
    expect(element).to have_css('li[data-index="1"]')
  end

  it 'enforces required fields in extent calculator' do
    now = Time.now.to_i
    resource = create(:resource, title: "Resource Title #{now}")
    visit "resources/#{resource.id}/edit"

    expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

    find('#other-dropdown').click
    click_on 'Calculate Extent'

    within '#extentCalculationModal' do
      fill_in 'extent_number_', with: ''

      click_on 'Create Extent'
      expect(page.driver.browser.switch_to.alert.text).to eq 'Please ensure that all required fields contain a value.'
    end
  end

  it 'can create a new digital object instance with a note to a resource' do
    now = Time.now.to_i
    resource = create(:resource, title: "Resource Title #{now}")

    visit "resources/#{resource.id}/edit"

    expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

    click_on 'Add Digital Object'

    within "div[data-id-path='resource_instances__0__digital_object_']" do
      find('.dropdown-toggle').click
    end

    wait_for_ajax

    within "div[data-id-path='resource_instances__0__digital_object_']" do
      click_on 'Create'
    end

    within '#resource_instances__0__digital_object__ref__modal' do
      fill_in 'Title', with: "Digital Object Title #{now}"
      fill_in 'Identifier', with: "Digital Object Identifier #{now}"

      click_on 'Add Note'

      select_element = find('select.top-level-note-type')
      select_element.select 'Summary'

      fill_in 'digital_object_notes__0__label_', with: 'Summary Label'

      page.execute_script("$('#digital_object_notes__0__content__0_').data('CodeMirror').setValue('Summary content')")
      page.execute_script("$('#digital_object_notes__0__content__0_').data('CodeMirror').save()")
      page.execute_script("$('#digital_object_notes__0__content__0_').data('CodeMirror').toTextArea()")
      textarea = find('#digital_object_notes__0__content__0_')
      expect(textarea.value).to eq('Summary content')

      click_on 'Create and Link'
    end

    # Click on save
    find('button', text: 'Save Resource', match: :first).click

    expect(page).to have_text "Resource #{resource.title} updated"

    element = find('.token-input-token .digital_object')
    expect(element).to have_text "Digital Object Title #{now}"
  end

  describe 'creating and linking a related accession from a resource form' do
    it 'can create and link a related accession from a resource form' do
      now = Time.now.to_i
      resource = create(:resource, title: "Resource Title #{now}")

      visit "resources/#{resource.id}/edit"

      expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

      click_on 'Add Related Accession'

      find('#resource_related_accessions_ .linker-wrapper .dropdown-toggle').click
      wait_for_ajax
      find('#resource_related_accessions_ .linker-create-btn').click

      within '#resource_related_accessions__0__ref__modal' do
        fill_in 'Identifier', with: "ACC_#{now}"
        fill_in 'Title', with: "Related Accession #{now}"
        fill_in 'Accession Date', with: '2026-01-05'

        click_on 'Create and Link'
      end

      expect(page).not_to have_css('#resource_related_accessions__0__ref__modal')

      element = find('#resource_related_accessions_ .token-input-token')
      expect(element).to have_text("Related Accession #{now}")

      find('button', text: 'Save Resource', match: :first).click
      expect(page).to have_text "Resource #{resource.title} updated"

      expect(page).to have_selector(
        "input[name='resource[related_accessions][0][_resolved]']",
        count: 1, visible: :all
      )
      expect(page).to have_selector(
        "input[name='resource[related_accessions][0][ref]']",
        count: 1, visible: :all
      )
    end

    it 'keeps a newly created related accession when a save fails validation' do
      now = Time.now.to_i
      resource = create(:resource, title: "Resource Title #{now}")

      visit "resources/#{resource.id}/edit"
      expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

      click_on 'Add Related Accession'

      find('#resource_related_accessions_ .linker-wrapper .dropdown-toggle').click
      wait_for_ajax
      find('#resource_related_accessions_ .linker-create-btn').click

      within '#resource_related_accessions__0__ref__modal' do
        fill_in 'Identifier', with: "ACC_#{now}"
        fill_in 'Title', with: "Created Accession #{now}"
        fill_in 'Accession Date', with: '2026-01-05'
        click_on 'Create and Link'
      end

      expect(page).not_to have_css('#resource_related_accessions__0__ref__modal')

      fill_in 'resource_title_', with: ''
      find('button', text: 'Save Resource', match: :first).click

      within '#form_messages' do
        expect(page).to have_selector(
          '.alert.alert-danger.with-hide-alert',
          visible: true,
          text: 'Title - Property is required but was missing'
        )
      end

      within '#resource_related_accessions_' do
        expect(page).to have_css('.token-input-token', text: "Created Accession #{now}")
      end
    end

    it 'shows validation errors when creating related accession with invalid data' do
      now = Time.now.to_i
      resource = create(:resource, title: "Resource Title #{now}")

      visit "resources/#{resource.id}/edit"
      expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

      click_on 'Add Related Accession'

      find('#resource_related_accessions_ .linker-wrapper .dropdown-toggle').click
      wait_for_ajax
      find('#resource_related_accessions_ .linker-create-btn').click

      within '#resource_related_accessions__0__ref__modal' do
        fill_in 'Title', with: "Invalid Accession #{now}"
        click_on 'Create and Link'
      end

      within '#resource_related_accessions__0__ref__modal' do
        expect(page).to have_css('.alert.alert-danger', text: /Identifier.*required/i)
        expect(page).to have_field('Title', with: "Invalid Accession #{now}")
      end

      within '#resource_related_accessions__0__ref__modal' do
        fill_in 'Identifier', with: "ACC_#{now}"
        fill_in 'Accession Date', with: '2026-01-05'
        click_on 'Create and Link'
      end

      expect(page).not_to have_css('#resource_related_accessions__0__ref__modal')

      element = find('#resource_related_accessions_ .token-input-token')
      expect(element).to have_text("Invalid Accession #{now}")
    end

    it 'can create multiple related accessions for a resource' do
      now = Time.now.to_i
      resource = create(:resource, title: "Resource Title #{now}")

      visit "resources/#{resource.id}/edit"
      expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

      click_on 'Add Related Accession'

      within '#resource_related_accessions_' do
        all('.linker-wrapper').first.find('.dropdown-toggle').click
        wait_for_ajax
        all('.linker-create-btn').first.click
      end

      within '#resource_related_accessions__0__ref__modal' do
        fill_in 'Identifier', with: "ACC1_#{now}"
        fill_in 'Title', with: "First Accession #{now}"
        fill_in 'Accession Date', with: '2026-01-05'
        click_on 'Create and Link'
      end

      click_on 'Add Related Accession'

      within '#resource_related_accessions_' do
        all('.linker-wrapper').last.find('.dropdown-toggle').click
        wait_for_ajax
        all('.linker-create-btn').last.click
      end

      within '#resource_related_accessions__1__ref__modal' do
        fill_in 'Identifier', with: "ACC2_#{now}"
        fill_in 'Title', with: "Second Accession #{now}"
        fill_in 'Accession Date', with: '2026-01-05'
        click_on 'Create and Link'
      end

      find('button', text: 'Save Resource', match: :first).click
      expect(page).to have_text "Resource #{resource.title} updated"

      within '#resource_related_accessions_' do
        tokens = all('.token-input-token')
        expect(tokens[0]).to have_text("First Accession #{now}")
        expect(tokens[1]).to have_text("Second Accession #{now}")
      end
    end
  end

  describe 'title field mixed content validation' do
    let(:resource) { create(:resource) }
    let(:edit_path) { "resources/#{resource.id}/edit" }
    let(:input_field_id) { 'resource_title_' }

    it_behaves_like 'validating mixed content'
  end

  context 'index view' do
    describe 'results table' do
      let(:now) { Time.now.to_i }
      let(:record_type) { 'resource' }
      let(:browse_path) { '/resources' }
      let(:record_1) do
        create(:resource,
          title: "Resource 1 #{now}",
          id_0: '1',
          level: 'collection',
          ead_id: "EAD_ID_2",
          resource_type: 'collection',
          finding_aid_status: 'completed',
          publish: true,
          restrictions: false,
          collection_management: {
            'processing_priority' => 'medium',
            'processors' => 'Processor 1'
          }
        )
      end
      let(:record_2) do
        create(:resource,
          title: "Resource 2 #{now}",
          id_0: '2',
          level: 'item',
          ead_id: "EAD_ID_1",
          resource_type: 'papers',
          finding_aid_status: 'in_progress',
          publish: false,
          restrictions: true,
          collection_management: {
            'processing_priority' => 'low',
            'processors' => 'Processor 2'
          }
        )
      end
      let(:initial_sort) { [record_1.title, record_2.title] }

      describe 'sorting' do
        let(:default_sort_key) { 'title_sort' }

        context 'with seven of eleven sortable columns showing' do
          include_context 'results table setup'

          let(:additional_browse_columns) do
            {
              4 => 'Resource Type',
              # 5 => 'Published',
              6 => 'Restrictions',
              7 => 'EAD ID'
            }
          end
          let(:column_headers) do
            {
              'Title' => 'title_sort',
              'Identifier' => 'identifier',
              'Level' => 'level',
              'Resource Type' => 'resource_type',
              # 'Published' => 'publish',
              'Restrictions' => 'restrictions',
              'EAD ID' => 'ead_id'
            }
          end
          let(:primary_sort_expectations) do
            {
              'title_sort' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              },
              'identifier' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              },
              'level' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              },
              'resource_type' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              },
              # 'publish' => {
              #   asc: [record_2.title, record_1.title],
              #   desc: [record_1.title, record_2.title]
              # },
              'restrictions' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              },
              'ead_id' => {
                asc: [record_2.title, record_1.title],
                desc: [record_1.title, record_2.title]
              }
            }
          end
          # Creates ties: level='collection' (same as record_1), restrictions=false (same as record_1)
          let(:record_3) do
            create(:resource,
              title: "Resource 3 #{now}",
              id_0: '3',
              level: 'collection',
              ead_id: "EAD_ID_3",
              resource_type: 'records',
              finding_aid_status: 'completed',
              publish: true,
              restrictions: false
            )
          end
          let(:secondary_sort_cases) do
            [
              {
                # Case 1: primary title_sort asc, secondary level asc - no-op since titles are unique
                primary_key:   'title_sort',
                primary_dir:   :asc,
                secondary_key: 'level',
                secondary_dir: :asc,
                expected_after_primary: [
                  record_1.title,
                  record_2.title,
                  record_3.title
                ],
                expected_after_both: [
                  record_1.title,
                  record_2.title,
                  record_3.title
                ]
              },
              {
                # Case 2: primary level asc, secondary title_sort desc - secondary changes order
                primary_key:   'level',
                primary_dir:   :asc,
                secondary_key: 'title_sort',
                secondary_dir: :desc,
                expected_after_primary: [
                  record_1.title,
                  record_3.title,
                  record_2.title
                ],
                expected_after_both: [
                  record_3.title,
                  record_1.title,
                  record_2.title
                ]
              }
            ]
          end

          it_behaves_like 'results table sorting'
        end

        context 'with the remaining four of eleven sortable columns showing, plus the title column' do
          include_context 'results table setup'

          let(:additional_browse_columns) do
            {
              2 => 'Finding Aid Status',
              3 => 'Processing Priority',
              4 => 'Processors',
              5 => 'URI'
            }
          end
          let(:column_headers) do
            {
              'Title' => 'title_sort',
              'Finding Aid Status' => 'finding_aid_status',
              'Processing Priority' => 'processing_priority',
              'Processors' => 'processors',
              'URI' => 'uri'
            }
          end
          let(:primary_sort_expectations) do
            {
              'title_sort' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              },
              'finding_aid_status' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              },
              'processing_priority' => {
                asc: [record_2.title, record_1.title],
                desc: [record_1.title, record_2.title]
              },
              'processors' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              },
              'uri' => uri_id_as_string_sort_expectations([record_1, record_2], ->(r) { r.title })
            }
          end
          # Creates ties: finding_aid_status='completed' (same as record_1), processing_priority='medium' (same as record_1)
          let(:record_3) do
            create(:resource,
              title: "Resource 3 #{now}",
              id_0: '3',
              level: 'collection',
              ead_id: "EAD_ID_3",
              resource_type: 'records',
              finding_aid_status: 'completed',
              publish: true,
              restrictions: false,
              collection_management: {
                'processing_priority' => 'medium',
                'processors' => 'Processor 3'
              }
            )
          end
          let(:secondary_sort_cases) do
            [
              {
                # Case 1: primary title_sort asc, secondary finding_aid_status asc - no-op since titles are unique
                primary_key:   'title_sort',
                primary_dir:   :asc,
                secondary_key: 'finding_aid_status',
                secondary_dir: :asc,
                expected_after_primary: [
                  record_1.title,
                  record_2.title,
                  record_3.title
                ],
                expected_after_both: [
                  record_1.title,
                  record_2.title,
                  record_3.title
                ]
              },
              {
                # Case 2: primary finding_aid_status asc, secondary title_sort desc - secondary changes order
                primary_key:   'finding_aid_status',
                primary_dir:   :asc,
                secondary_key: 'title_sort',
                secondary_dir: :desc,
                expected_after_primary: [
                  record_1.title,
                  record_3.title,
                  record_2.title
                ],
                expected_after_both: [
                  record_3.title,
                  record_1.title,
                  record_2.title
                ]
              }
            ]
          end

          it_behaves_like 'results table sorting'
        end
      end

      # Skipped due to ANW-2543 publish issue when running specs
      xdescribe 'boolean columns' do
        include_context 'results table setup'

        let(:additional_browse_columns) do
          {
            5 => 'Published'
          }
        end
        let(:boolean_column_expectations) do
          {
            'publish' => %w[True False]
          }
        end

        it_behaves_like 'results table boolean columns'
      end
    end
  end

  describe 'Linked Agents is_primary behavior' do
    let(:record_type) { 'resource' }
    let(:agent) { create(:agent_person) }
    let(:record) do
      create(
        :resource,
        title: "Resource Title #{Time.now.to_i}",
        linked_agents: [
          { ref: agent.uri, role: 'creator' }
        ],
        rights_statements: [
          build(
            :json_rights_statement,
            rights_type: 'copyright',
            status: 'copyrighted',
            jurisdiction: 'AU',
            start_date: Time.now.strftime('%Y-%m-%d'),
            linked_agents: [
              { ref: agent.uri, role: 'rights_holder' }
            ]
          )
        ]
      )
    end
    let(:edit_path) { "/resources/#{record.id}/edit" }

    before do
      set_repo @repository
      login_admin_and_select_repository(@repository)
    end

    it_behaves_like 'supporting is_primary on top-level linked agents'
    it_behaves_like 'not supporting is_primary on rights statement linked agents'
  end

  context 'exports' do
    describe 'dropdown behavior' do
      it 'closes the export dropdown menu after Download EAD and Download MARCXML are clicked' do
        now = Time.now.to_i
        resource = create(:resource, title: "Resource Title #{now}")

        visit "resources/#{resource.id}"

        expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

        expect(page).to have_css '#export-dropdown-toggle + .dropdown-menu', visible: false
        click_on 'Export'
        expect(page).to have_css '#export-dropdown-toggle + .dropdown-menu', visible: true
        click_on 'Download EAD'
        expect(page).to have_css '#export-dropdown-toggle + .dropdown-menu', visible: false
        click_on 'Export'
        expect(page).to have_css '#export-dropdown-toggle + .dropdown-menu', visible: true
        click_on 'Download MARCXML'
        expect(page).to have_css '#export-dropdown-toggle + .dropdown-menu', visible: false
      end
    end

    describe 'EAD' do
      it 'has the Include URIs checkbox checked by default inside the EAD Export dropdown menu' do
        now = Time.now.to_i
        resource = create(:resource, title: "Resource Title #{now}")

        visit "resources/#{resource.id}"

        expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

        within '#form_download_ead', visible: false do
          element = find('#include-uris', visible: false)
          expect(element.checked?).to eq true
        end
      end

      it 'exports and downloads the resource to xml' do
        now = Time.now.to_i
        resource = create(:resource, title: "Resource Title #{now}")

        visit "resources/#{resource.id}"

        expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

        files = Dir.glob(File.join(Dir.tmpdir, '*_ead.xml'))
        files.each do |file|
          File.delete file
        end

        click_on 'Export'

        wait_for_ajax

        within('.dropdown-menu') do
          click_link('Download EAD')
        end

        files = Dir.glob(File.join(Dir.tmpdir, '*_ead.xml'))
        expect(files.length).to eq 1
        file = File.read(files[0])
        expect(file).to include(resource.title)
      end
    end

    describe 'digital object template' do
      it 'exports a prefilled CSV template to import digital objects to archival objects' do
        now = Time.now.to_i
        resource = create(:resource, title: "Resource Title #{now}")
        archival_objects = create_list(:archival_object, 10, title: "Archival Object Title #{now}", :resource => { ref: resource.uri })

        visit "resources/#{resource.id}"

        expect(page).to have_selector('h2', visible: true, text: "#{resource.title} Resource")

        files = Dir.glob(File.join(Dir.tmpdir, '*.csv'))
        files.each do |file|
          File.delete file
        end

        click_on 'Export'
        expect(page).to have_css '#export-dropdown-toggle + .dropdown-menu', visible: true
        click_on 'Download Digital Object Template'

        files = Dir.glob(File.join(Dir.tmpdir, '*.csv'))
        expect(files.length).to eq 1
        file = File.read(files[0])
        csv_generated = CSV.parse(file)

        # Load original CSV template
        csv_template_path = File.join(ASUtils.find_base_directory, 'frontend', 'public', 'bulk_import_templates', 'bulk_import_DO_template.csv')
        csv_template = CSV.read(csv_template_path)
        csv_template_columns = csv_template[0]
        csv_template_column_explanations = csv_template[1]

        expect(csv_template_columns).to eq csv_generated[1]
        expect(csv_template_column_explanations).to eq csv_generated[2]

        for x in 0..(archival_objects.length - 1)
          expect(csv_generated[x + 3]).to include resource.uri
          expect(csv_generated[x + 3]).to include archival_objects[x].uri
        end
      end
    end

    describe 'PDF' do
      let(:now) { Time.now.to_i }
      let(:resource) { create(:resource, title: "Resource PDF export #{now}") }

      it 'is not available to repository-managers' do
        visit "resources/#{resource.id}"
        expect(page).to have_css('#export-dropdown-toggle')
        expect(page).not_to have_css('#print-to-pdf-dropdown', visible: :all)
      end

      context 'options configuration' do
        before do
          login_admin
          select_repository(@repository)
        end

        it 'includes template parameters in its data-print-to-pdf-url attribute' do
          visit "resources/#{resource.id}"
          print_to_pdf_dropdown = find('#print-to-pdf-dropdown', visible: false)

          expect(print_to_pdf_dropdown['data-print-to-pdf-url']).to include "include_unpublished=%24%7Binclude_unpublished%7D"
          expect(print_to_pdf_dropdown['data-print-to-pdf-url']).to include "include_uris=%24%7Binclude_uris%7D"
        end

        describe 'include unpublished records checkbox' do
          context 'when the user repository preferences sets "Include Unpublished Records in Exports?" to false' do
            before :each do
              find('#user-menu-dropdown').click
              click_on 'Repository Preferences (admin)'
              uncheck 'Include Unpublished Records in Exports?'
              click_on 'Save Preferences'
              visit "resources/#{resource.id}"
            end

            it 'has the checkbox unchecked by default' do
              include_unpublished_checkbox = find('#include-unpublished-pdf', visible: false)
              expect(include_unpublished_checkbox).not_to be_checked
            end
          end

          context 'when the user repository preferences sets "Include Unpublished Records in Exports?" to true' do
            before :each do
              find('#user-menu-dropdown').click
              click_on 'Repository Preferences (admin)'
              check 'Include Unpublished Records in Exports?'
              click_on 'Save Preferences'
              visit "resources/#{resource.id}"
            end

            it 'has the checkbox checked by default' do
              include_unpublished_checkbox = find('#include-unpublished-pdf', visible: false)
              expect(include_unpublished_checkbox).to be_checked
            end
          end

          context 'when the user toggles the checkbox via the record pane toolbar' do
            before :each do
              visit "resources/#{resource.id}"
              within '.record-toolbar' do
                find('#export-dropdown-toggle').click
                find('.print-to-pdf-action').hover
              end
            end

            it 'allows toggling the checkbox on and off' do
              include_unpublished_checkbox = find('#include-unpublished-pdf', visible: true)
              aggregate_failures "include unpublishedcheckbox toggling" do
                expect(include_unpublished_checkbox).to be_checked

                include_unpublished_checkbox.uncheck
                expect(include_unpublished_checkbox).not_to be_checked

                include_unpublished_checkbox.check
                expect(include_unpublished_checkbox).to be_checked

                include_unpublished_checkbox.uncheck
                expect(include_unpublished_checkbox).not_to be_checked
              end
            end
          end
        end

        describe 'include URIs checkbox' do
          it 'allows toggling the checkbox on and off' do
            visit "resources/#{resource.id}"
            within '.record-toolbar' do
              find('#export-dropdown-toggle').click
              find('.print-to-pdf-action').hover
            end

            include_uris_checkbox = find('#include-uris-pdf', visible: true)
            aggregate_failures "include URIs checkbox toggling" do
              expect(include_uris_checkbox).not_to be_checked

              include_uris_checkbox.check
              expect(include_uris_checkbox).to be_checked

              include_uris_checkbox.uncheck
              expect(include_uris_checkbox).not_to be_checked

              include_uris_checkbox.check
              expect(include_uris_checkbox).to be_checked
            end
          end
        end
      end
    end
  end

  context 'Related Accessions browse modal' do
    describe 'results table' do
      let(:now) { Time.now.to_i }
      let(:record_type) { 'accession' }
      let(:record_1) do
        create(:accession,
          title: "Accession 1 #{now}",
          id_0: "1",
          accession_date: Time.now.strftime('%Y-%m-%d'),
          acquisition_type: 'gift',
          resource_type: 'papers',
          restrictions_apply: false,
          publish: true,
          access_restrictions: false,
          use_restrictions: false,
          dates: [build(:date)],
          extents: [build(:extent)]
        )
      end
      let(:record_2) do
        create(:accession,
          title: "Accession 2 #{now}",
          id_0: "2",
          accession_date: (Time.at(now) - 86400).strftime('%Y-%m-%d'),
          acquisition_type: 'deposit',
          resource_type: 'collection',
          restrictions_apply: true,
          publish: false,
          access_restrictions: true,
          use_restrictions: true,
          dates: [build(:date)],
          extents: [build(:extent)]
        )
      end
      let(:initial_sort) { [record_1.title, record_2.title] }

      describe 'sorting' do
        let(:default_sort_key) { 'title_sort' }
        let(:is_modal) { true }

        context 'with seven of ten sortable columns showing' do
          include_context 'results table setup'

          def go_to_results_table
            visit '/resources/new'
            click_on 'Add Related Accession'
            expect(page).to have_css('#resource_related_accessions__0__ref__combobox')
            within '#resource_related_accessions__0__ref__combobox' do
              find('button.dropdown-toggle').click
              expect(page).to have_css('ul.dropdown-menu.show')
              click_on 'Browse'
            end
            expect(page).to have_css('#resource_related_accessions__0__ref__modal')
          end

          after do
            within '#resource_related_accessions__0__ref__modal' do
              click_on 'Cancel'
            end
          end

          let(:additional_browse_columns) do
            {
              4 => 'Acquisition Type',
              5 => 'Resource Type',
              6 => 'Restrictions Apply',
              # 7 => 'Published'
            }
          end
          let(:column_headers) do
            {
              'Title' => 'title_sort',
              'Identifier' => 'identifier',
              'Accession Date' => 'accession_date',
              'Acquisition Type' => 'acquisition_type',
              'Resource Type' => 'resource_type',
              'Restrictions Apply' => 'restrictions_apply'
              # 'Publish' => 'publish',
            }
          end
          let(:primary_sort_expectations) do
            {
              'title_sort' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              },
              'identifier' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              },
              'accession_date' => {
                asc: [record_2.title, record_1.title],
                desc: [record_1.title, record_2.title]
              },
              'acquisition_type' => {
                asc: [record_2.title, record_1.title],
                desc: [record_1.title, record_2.title]
              },
              'resource_type' => {
                asc: [record_2.title, record_1.title],
                desc: [record_1.title, record_2.title]
              },
              'restrictions_apply' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              }
              # 'publish' => {
              #   asc: [record_2.title, record_1.title],
              #   desc: [record_1.title, record_2.title]
              # },
            }
          end

          # Optional third record for secondary sort tests
          # Creates ties: acquisition_type='gift' (same as record_1), restrictions_apply=false (same as record_1)
          let(:record_3) do
            create(:accession,
              title: "Accession 3 #{now}",
              id_0: "3",
              accession_date: (Time.at(now) - 172800).strftime('%Y-%m-%d'),
              acquisition_type: 'gift',
              resource_type: 'publications',
              restrictions_apply: false,
              publish: true,
              access_restrictions: false,
              use_restrictions: false,
              dates: [build(:date)],
              extents: [build(:extent)]
            )
          end
          let(:secondary_sort_cases) do
            [
              {
                # Case 1: primary title_sort asc, secondary acquisition_type asc - no-op since titles are unique
                primary_key:   'title_sort',
                primary_dir:   :asc,
                secondary_key: 'acquisition_type',
                secondary_dir: :asc,
                expected_after_primary: [
                  record_1.title,
                  record_2.title,
                  record_3.title
                ],
                expected_after_both: [
                  record_1.title,
                  record_2.title,
                  record_3.title
                ]
              },
              {
                # Case 2: primary acquisition_type asc, secondary title_sort desc - secondary changes order
                primary_key:   'acquisition_type',
                primary_dir:   :asc,
                secondary_key: 'title_sort',
                secondary_dir: :desc,
                expected_after_primary: [
                  record_2.title,
                  record_1.title,
                  record_3.title
                ],
                expected_after_both: [
                  record_2.title,
                  record_3.title,
                  record_1.title
                ]
              }
            ]
          end

          it_behaves_like 'results table sorting'
        end

        context 'with the remaining three of ten sortable columns showing, plus the title column' do
          include_context 'results table setup'

          def go_to_results_table
            visit '/resources/new'
            click_on 'Add Related Accession'
            expect(page).to have_css('#resource_related_accessions__0__ref__combobox')
            within '#resource_related_accessions__0__ref__combobox' do
              find('button.dropdown-toggle').click
              expect(page).to have_css('ul.dropdown-menu.show')
              click_on 'Browse'
            end
            expect(page).to have_css('#resource_related_accessions__0__ref__modal')
          end

          after do
            within '#resource_related_accessions__0__ref__modal' do
              click_on 'Cancel'
            end
          end

          let(:additional_browse_columns) do
            {
              2 => 'Access Restrictions',
              3 => 'Use Restrictions',
              4 => 'URI'
            }
          end
          let(:column_headers) do
            {
              'Title' => 'title_sort',
              'Access Restrictions' => 'access_restrictions',
              'Use Restrictions' => 'use_restrictions',
              'URI' => 'uri'
            }
          end
          let(:primary_sort_expectations) do
            {
              'title_sort' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              },
              'access_restrictions' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              },
              'use_restrictions' => {
                asc: [record_1.title, record_2.title],
                desc: [record_2.title, record_1.title]
              },
              'uri' => uri_id_as_string_sort_expectations([record_1, record_2], ->(r) { r.title })
            }
          end
          # Creates ties: access_restrictions=false (same as record_1), use_restrictions=false (same as record_1)
          let(:record_3) do
            create(:accession,
              title: "Accession 3 #{now}",
              id_0: "3",
              accession_date: (Time.at(now) - 172800).strftime('%Y-%m-%d'),
              acquisition_type: 'gift',
              resource_type: 'publications',
              restrictions_apply: false,
              publish: true,
              access_restrictions: false,
              use_restrictions: false,
              dates: [build(:date)],
              extents: [build(:extent)]
            )
          end
          let(:secondary_sort_cases) do
            [
              {
                # Case 1: primary title_sort asc, secondary access_restrictions asc - no-op since titles are unique
                primary_key:   'title_sort',
                primary_dir:   :asc,
                secondary_key: 'access_restrictions',
                secondary_dir: :asc,
                expected_after_primary: [
                  record_1.title,
                  record_2.title,
                  record_3.title
                ],
                expected_after_both: [
                  record_1.title,
                  record_2.title,
                  record_3.title
                ]
              },
              {
                # Case 2: primary access_restrictions asc, secondary title_sort desc - secondary changes order
                primary_key:   'access_restrictions',
                primary_dir:   :asc,
                secondary_key: 'title_sort',
                secondary_dir: :desc,
                expected_after_primary: [
                  record_1.title,
                  record_3.title,
                  record_2.title
                ],
                expected_after_both: [
                  record_3.title,
                  record_1.title,
                  record_2.title
                ]
              }
            ]
          end

          it_behaves_like 'results table sorting'
        end
      end
    end
  end

  describe 'Manage Top Containers modal' do
    before(:all) do
      set_repo @repository
      @managed_resource = create(:resource, title: "Managed Resource #{Time.now.to_i}")
      @managed_container = create(:top_container, indicator: "Managed Box #{Time.now.to_i}")
      create(:archival_object,
        title: "Managed Resource Object #{Time.now.to_i}",
        resource: { ref: @managed_resource.uri },
        instances: [build(:json_instance,
          :sub_container => build(:json_sub_container,
            :top_container => { ref: @managed_container.uri }))]
      )
      run_all_indexers
    end

    it 'opens from the resource edit toolbar and shows linked containers' do
      visit "/resources/#{@managed_resource.id}/edit"

      find('#other-dropdown button').click
      click_button 'Manage Top Containers'

      within '#accessTopContainersModal' do
        wait_for_ajax
        expect(page).to have_css('#bulk_operation_results tbody tr')
        expect(page).to have_content(@managed_container.indicator)
      end
    end

    it 'allows inline editing of a container and shows a success message' do
      new_indicator = "Updated Box #{Time.now.to_i}"

      visit "/resources/#{@managed_resource.id}/edit"

      find('#other-dropdown button').click
      click_button 'Manage Top Containers'

      within '#accessTopContainersModal' do
        wait_for_ajax
        within '#bulk_operation_results tbody tr', text: @managed_container.indicator do
          find('.inline-tc-edit-btn').click
        end
      end

      within '#accessTopContainerSubModal' do
        fill_in 'top_container[indicator]', with: new_indicator
        find("button[type='submit']").click
      end

      within '#accessTopContainersModal' do
        wait_for_ajax
        expect(page).to have_css('.alert.alert-success')

        within '#bulk_operation_results tbody tr' do
          find('.inline-tc-view-btn').click
        end
      end

      within '#accessTopContainerSubModal' do
        wait_for_ajax
        expect(page).to have_content(new_indicator)
      end
    end
  end

  context 'when multilingual content enabled' do
    before do
      AppConfig[:multilingual_content] = true
    end

    after do
      AppConfig[:multilingual_content] = false
    end

    it_behaves_like 'a multilingual parent record', 'resource'

    it 'can create a resource, but lang_description is required' do
      now = Time.now.to_i

      click_on 'Create'
      click_on 'Resource'
      fill_in 'resource_title_', with: "MLC Resource Title #{now}"
      fill_in 'resource_id_0_', with: "mlc #{now}"
      fill_in 'resource_id_1_', with: "1 #{now}"

      element = find('#resource_lang_materials__0__language_and_script__language_')
      element.click
      element.send_keys('AU')
      element.send_keys(:tab)

      element = find('#resource_finding_aid_language_')
      element.click
      element.send_keys('ENG')
      element.send_keys(:tab)

      element = find('#resource_finding_aid_script_')
      element.click
      element.send_keys('Latin')
      element.send_keys(:tab)

      select 'Single', from: 'resource_dates__0__date_type_'
      wait_for_ajax
      fill_in 'resource_dates__0__begin_', with: '2000'
      select 'Collection', from: 'resource_level_'
      fill_in 'resource_extents__0__number_', with: '1'
      select 'Cubic Feet', from: 'resource_extents__0__extent_type_'

      # Click on save
      find('button', text: 'Save Resource', match: :first).click

      expect(page).to have_text "Language - Property is required but was missing"
      expect(page).to have_text "Script - Property is required but was missing"

      element = find('#resource_lang_descriptions__0__language_')
      element.click
      element.send_keys('Eng')
      element.send_keys(:tab)

      element = find('#resource_lang_descriptions__0__script_')
      element.click
      element.send_keys('Lat')
      element.send_keys(:tab)

      find('button', text: 'Save Resource', match: :first).click

      expect(page).to have_text "Resource MLC Resource Title #{now} created"
    end

    context 'language selector dropdown' do
      let(:now) { Time.now.to_i }
      let(:english_title) { "English Title #{now}" }

      let(:resource) do
        create(:json_resource,
               title: english_title,
               instances: [],
               dates: [build(:json_date, date_type: 'single')],
               lang_descriptions: [
                 JSONModel(:language_and_script_of_description).new(
                   'language' => 'eng', 'script' => 'Latn', 'is_primary' => true
                 ),
                 JSONModel(:language_and_script_of_description).new(
                   'language' => 'fre', 'script' => 'Latn', 'is_primary' => false
                 )
               ])
      end

      before do
        set_repo @repository
        login_user(@user)
        ensure_repository_access
        select_repository(@repository)

        visit "resources/#{resource.id}/edit"
        wait_for_ajax
      end

      it 'shows the language selector dropdown, defaulting to the primary language value' do
        expect(page).to have_css('#language-of-description-dropdown')
        expect(page).to have_field('resource_title_', with: english_title)
      end

      it 'updates the URL when a non-primary language is selected from the dropdown' do
        within '#language-of-description-dropdown' do
          find('.dropdown-toggle').click
          find('input[type="radio"][value="fre_Latn"]').choose
        end
        wait_for_ajax

        expect(page.current_url).to include('language_of_description=fre_Latn')
      end

      it 'shows the selected language on the language selector dropdown' do
        toggle = find('#language-of-description-dropdown .dropdown-toggle')
        expect(toggle).to have_text('English')
        expect(toggle['aria-label']).to eq('Current Language: English')

        within '#language-of-description-dropdown' do
          find('.dropdown-toggle').click
          find('input[type="radio"][value="fre_Latn"]').choose
        end
        wait_for_ajax

        toggle = find('#language-of-description-dropdown .dropdown-toggle')
        expect(toggle).to have_text('French')
        expect(toggle['aria-label']).to eq('Current Language: French')
        expect(find('input[type="radio"][value="fre_Latn"]', visible: :all)).to be_checked
      end

      it 'updates the subrecord language badges to the selected language' do
        within '#resource_dates_' do
          expect(page).to have_css('.mlc-badge', text: 'ENG')
        end

        within '#language-of-description-dropdown' do
          find('.dropdown-toggle').click
          find('input[type="radio"][value="fre_Latn"]').choose
        end
        wait_for_ajax

        within '#resource_dates_' do
          expect(page).to have_css('.mlc-badge', text: 'FRE')
        end
      end

      it 'saves non-primary language edits to that language without modifying the primary language' do
        within '#language-of-description-dropdown' do
          find('.dropdown-toggle').click
          find('input[type="radio"][value="fre_Latn"]').choose
        end
        wait_for_ajax

        french_title = "French Title #{now}"
        fill_in 'resource_title_', with: french_title
        find('button', text: 'Save Resource', match: :first).click
        wait_for_ajax

        expect(page).to have_text "Resource #{french_title} updated"

        visit "resources/#{resource.id}/edit?language_of_description=eng_Latn"
        wait_for_ajax
        expect(page).to have_field('resource_title_', with: english_title)

        visit "resources/#{resource.id}/edit?language_of_description=fre_Latn"
        wait_for_ajax
        expect(page).to have_field('resource_title_', with: french_title)
      end
    end

    context 'primary language preview' do
      let(:resource) { create(:resource) }
      let(:title_group) { find('#resource_title_').ancestor('.form-group') }
      let(:preview) { title_group.find('details.mlc-preview') }

      before do
        set_repo @repository
        login_user(@user)
        ensure_repository_access
        select_repository(@repository)

        visit "resources/#{resource.id}/edit"
        wait_for_ajax
      end

      it 'appears below the field, collapsed' do
        expect(title_group).to have_xpath(".//textarea[@id='resource_title_']/following-sibling::details[contains(@class, 'mlc-preview')]")
        expect(preview).not_to be_matches_css('[open]')
        expect(preview).to have_css('summary', text: 'Show SPA')
        expect(preview).not_to have_css('.mlc-preview__content', visible: true)
      end

      it 'can be expanded and collapsed again' do
        preview.find('summary').click
        expect(preview).to have_css('summary', text: 'Hide SPA')
        expect(preview).to have_css('.mlc-preview__content', visible: true)

        preview.find('summary').click
        expect(preview).to have_css('summary', text: 'Show SPA')
        expect(preview).not_to have_css('.mlc-preview__content', visible: true)
      end

      it 'copies the preview text and says so until the preview is collapsed' do
        preview.find('summary').click
        content = preview.find('.mlc-preview__content').text

        copy_button = preview.find('button.mlc-preview__copy')
        expect(copy_button['aria-label']).to eq('Copy Title (SPA)')
        copy_button.click
        expect(copy_button).to have_text('Copied')

        execute_script("var input = document.createElement('input'); input.id = 'mlc_preview_paste'; document.body.appendChild(input);")
        paste_target = find('#mlc_preview_paste')
        paste_target.click
        paste_key = page.driver.browser.capabilities.platform_name =~ /^mac/ ? :command : :control
        paste_target.send_keys([paste_key, 'v'])
        expect(page).to have_field('mlc_preview_paste', with: content)

        preview.find('summary').click
        preview.find('summary').click
        expect(copy_button).to have_text('Copy')
        expect(copy_button).not_to have_text('Copied')
      end
    end
  end

  context 'when multilingual content disabled' do
    before do
      AppConfig[:multilingual_content] = false
    end

    it_behaves_like 'a non-multilingual parent record', 'resource'

  end

  describe 'view-only permissions' do
    before(:all) do
      @view_only_repo = create(:repo, repo_code: "view_only_resources_#{Time.now.to_i}", publish: true)
      set_repo(@view_only_repo)
      @view_only_tc = create(:top_container, indicator: "View Only Box #{Time.now.to_i}")
      @published_resource = create(:resource,
        title: "Published Resource #{Time.now.to_i}",
        publish: true,
        instances: [build(:json_instance,
          sub_container: build(:json_sub_container,
            top_container: { ref: @view_only_tc.uri }))]
      )
      @view_only_user = create_user(@view_only_repo => ['repository-viewers'])

      run_periodic_index
    end

    before(:each) do
      login_user_and_select_repository(@view_only_user, @view_only_repo)
    end

    it 'sees only the View Published button on resource show page' do
      visit "/resources/#{@published_resource.id}"
      wait_for_ajax

      within '.record-toolbar' do
        expect(page).to have_link('View Published')
        expect(page).not_to have_link('Edit')
        expect(page).not_to have_button('Save')
        expect(page).not_to have_css('#merge-dropdown')
        expect(page).not_to have_css('#transfer-dropdown')
      end
    end

    it 'cannot access the resource edit page' do
      visit "/resources/#{@published_resource.id}/edit"
      expect(page).to have_text('Unable to Access Page')
    end

    it 'can click View Published to open PUI' do
      visit "/resources/#{@published_resource.id}"
      wait_for_ajax

      view_published_link = find_link('View Published')
      expect(view_published_link[:href]).to include('/repositories/')
      expect(view_published_link[:href]).to include('/resources/')
      expect(view_published_link[:target]).to eq('_blank')
    end

    it 'can open the View Top Containers modal from the resource show page' do
      visit "/resources/#{@published_resource.id}"
      expect(page).to have_css('.access-top-containers-btn:not([disabled])')

      click_button 'View Top Containers'

      within '#accessTopContainersModal' do
        wait_for_ajax
        expect(page).to have_css('#topContainersManageForRecord')
      end
    end

    it 'does not show Edit buttons in the View Top Containers modal' do
      visit "/resources/#{@published_resource.id}"
      expect(page).to have_css('.access-top-containers-btn:not([disabled])')

      click_button 'View Top Containers'

      within '#accessTopContainersModal' do
        wait_for_ajax
        expect(page).not_to have_css('.inline-tc-edit-btn')
      end
    end
  end
end
