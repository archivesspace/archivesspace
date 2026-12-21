# frozen_string_literal: true

def search(uuid)
  visit STAFF_URL

  fill_in 'global-search-box', with: uuid
  find('#global-search-button').click
end

def login_admin
  visit "#{STAFF_URL}/logout" # ensure we are logged out before trying to login

  page.has_xpath? '//input[@id="login"]'

  within 'form.login' do
    fill_in 'username', with: 'admin'
    fill_in 'password', with: 'admin'
    click_on 'Sign In'
  end

  expect(page).not_to have_content('Please Sign In')
  expect(page).to have_content 'Welcome to ArchivesSpace'
  expect(page).to have_content 'Your friendly archives management tool.'
  element = find('.global-header .user-container')
  expect(element.text.strip).to eq 'admin'
end

def login_archivist
  login_new_repository_user('archivist-user', 'repository-archivists')
end

def login_viewer
  login_new_repository_user('viewer-user', 'repository-viewers')
end

def login_new_repository_user(username_prefix, group)
  username = "#{username_prefix}-#{SecureRandom.uuid}"

  login_admin

  visit "#{STAFF_URL}/users/new"

  fill_in 'user_username_', with: username
  fill_in 'user_name_', with: username
  fill_in 'user_password_', with: username
  fill_in 'user_confirm_password_', with: username

  find('#create_account').click

  expect(page).to have_text "User Created: #{username}"

  visit "#{STAFF_URL}/users/manage_access"

  find_user_element = find_user_table_row_in_manage_user_access_page(username)

  within find_user_element do
    click_on 'Edit Groups'
  end

  check group

  click_on 'Update Account'

  expect(page).to have_text 'User Saved'

  visit "#{STAFF_URL}/logout"

  fill_in 'username', with: username
  fill_in 'password', with: username

  click_on 'Sign In'

  expect(page).to have_css('.global-header .user-container', text: username)
end

SharedTestRecords = Struct.new(:created, :repository_id).new

def ensure_test_records_exist
  ensure_test_repository_exists

  return if SharedTestRecords.created

  ensure_test_user_exists
  ensure_test_agent_exists
  ensure_test_subject_exists
  ensure_test_accession_exists
  ensure_test_classification_exists
  ensure_test_location_exists
  ensure_test_container_profile_exists

  SharedTestRecords.created = true
end

# Waits for the response page, whether the record was saved or rejected (e.g. as a duplicate)
def save_new_record_form(button = 'Save', **)
  form_path = URI.parse(current_url).path

  click_on(button, **)

  expect(page).to have_no_current_path(form_path)
end

# Ensure the system has at least one repository
def ensure_test_repository_exists
  menu_items = all('.global-header .global-header-nav li')

  # Three items on the header menu means no repository has been created yet.
  if menu_items.length == 3
    click_on 'System'
    click_on 'Manage Repositories'
    click_on 'Create Repository'

    fill_in 'repository_repository__repo_code_', with: 'repository_test'
    fill_in 'repository_repository__name_', with: 'Repository Test'
    find('#repository_repository__publish_').check
    click_on 'Save'

    expect(page).to have_css('.alert.alert-success.with-hide-alert', text: 'Repository Created')
    expect(page).to have_css('.alert.alert-info.with-hide-alert', text: 'Repository is Currently Selected')

    visit STAFF_URL
  end

  ensure_test_repository_selected
end

def ensure_test_repository_selected
  click_on 'Select Repository'
  within '.dropdown-menu' do
    find('select').select 'repository_test'
    click_on 'Select Repository'
  end
  expect(find('.alert.alert-success').text).to eq 'The Repository repository_test is now active'

  unless SharedTestRecords.repository_id
    click_on 'repository_test'
    SharedTestRecords.repository_id = current_url.split('/').pop
  end
  @repository_id = SharedTestRecords.repository_id
rescue Capybara::ElementNotFound
  visit STAFF_URL
  click_on 'System'
  click_on 'Manage Repositories'
  click_on 'Create Repository'

  fill_in 'repository_repository__repo_code_', with: 'repository_test'
  fill_in 'repository_repository__name_', with: 'Repository Test'
  find('#repository_repository__publish_').check
  click_on 'Save'

  expect(page).to have_css('.alert.alert-success.with-hide-alert', text: 'Repository Created')
  expect(page).to have_css('.alert.alert-info.with-hide-alert', text: 'Repository is Currently Selected')

  visit STAFF_URL
  click_on 'repository_test'
  @repository_id = current_url.split('/').pop
end

def ensure_test_user_exists
  visit "#{STAFF_URL}/users/new"

  fill_in 'user_username_', with: 'test'
  fill_in 'user_name_', with: 'test'
  fill_in 'user_password_', with: 'test'
  fill_in 'user_confirm_password_', with: 'test'
  check 'user_is_admin_'

  click_on 'Create Account', match: :first

  expect(page).to have_text(/User Created: test|Username - Username 'test' is already in use/)
end

def ensure_test_agent_exists
  visit "#{STAFF_URL}/agents/agent_person/new"
  check 'Publish'
  fill_in 'Primary Part of Name', with: 'test_agent'
  save_new_record_form
end

def ensure_test_subject_exists
  visit "#{STAFF_URL}/subjects/new"
  select 'Art & Architecture Thesaurus', from: 'subject_source_'
  select 'Cultural context', from: 'subject_terms__0__term_type_'
  fill_in 'subject_terms__0__term_', with: 'test_subject_term'
  save_new_record_form
end

def ensure_test_accession_exists
  visit "#{STAFF_URL}/accessions/new"
  fill_in 'accession_id_0_', with: 'test_accession'
  fill_in 'accession_title_', with: 'test_accession'

  # Temporary guard until ANW-2772 adds lang description subrecord under all configurations
  add_lang_description('accession', language: 'English', script: 'Latin') if page.has_css?('#accession_lang_descriptions_')

  save_new_record_form
end

def ensure_test_classification_exists
  visit "#{STAFF_URL}/classifications/new"
  fill_in 'classification_identifier_', with: 'test_classification'
  fill_in 'classification_title_', with: 'test_classification'
  save_new_record_form
end

def ensure_test_location_exists
  visit "#{STAFF_URL}/locations/new"
  fill_in 'Building', with: 'test_location'
  fill_in 'Barcode', with: 'test_location'
  fill_in 'Classification', with: 'test_location'
  save_new_record_form('Save', match: :first)
end

def ensure_test_container_profile_exists
  visit "#{STAFF_URL}/container_profiles/new"

  fill_in 'Name', with: 'test_container_profile'
  fill_in 'Depth', with: '1.1'
  fill_in 'Height', with: '2.2'
  fill_in 'Width', with: '3.3'
  save_new_record_form('Save', match: :first)
end

def find_user_table_row_in_manage_user_access_page(username)
  loop do
    begin
      return find 'tr', text: username
    rescue Capybara::ElementNotFound
      # Pass to proceed to the next page.
    end

    begin
      find('a[title="Next"]').click
    rescue Capybara::ElementNotFound
      raise "User #{username} was not found in the manage user access page."
    end
  end
end

def create_resource(uuid)
  visit "#{STAFF_URL}/resources/new"

  fill_in 'resource_title_', with: "Resource #{uuid}"
  fill_in 'resource_id_0_', with: "Resource #{uuid}"
  find('#resource_publish_').check
  select 'Class', from: 'resource_level_'

  # Temporary guard until ANW-2772 adds lang description subrecord under all configurations
  add_lang_description('resource', language: 'English', script: 'Latin') if page.has_css?('#resource_lang_descriptions_')

  languages = all('#resource_lang_materials_ .subrecord-form-list li')
  click_on 'Add Language of Materials' if languages.length == 0
  element = find('#resource_lang_materials__0__language_and_script__language_')
  element.send_keys(ORIGINAL_LANGUAGE)
  element.send_keys(:tab)

  select 'Single', from: 'resource_dates__0__date_type_'
  within '.input-group.date' do
    fill_in 'resource_dates__0__begin_', with: ORIGINAL_RESOURCE_DATE
  end
  @resource_number_of_dates = 1

  fill_in 'resource_extents__0__number_', with: '10'
  select 'Cassettes', from: 'resource_extents__0__extent_type_'
  @resource_number_of_extents = 1

  element = find('#resource_finding_aid_language_')
  element.send_keys('ENG')
  element.send_keys(:tab)

  element = find('#resource_finding_aid_script_')
  element.send_keys('Latin')
  element.send_keys(:tab)

  click_on 'Add Note'
  within '#resource_notes_' do
    note_type = find('.top-level-note-type')
    note_type.select 'Abstract'
    fill_in 'Label', with: @uuid
    check 'Publish'
    page.execute_script("$('#resource_notes__0__content__0_').data('CodeMirror').setValue('#{@uuid}')")
  end

  @resource_number_of_instances = 0

  find('button', text: 'Save Resource', match: :first).click

  expect(page).to have_text "Resource Resource #{uuid} created"

  uri_parts = current_url.split('/')
  uri_parts.pop
  @resource_id = uri_parts.pop
end

def create_digital_object(uuid, publish: false)
  visit "#{STAFF_URL}/digital_objects/new"

  fill_in 'digital_object_digital_object_id_', with: "Digital Object Identifier #{uuid}"
  fill_in 'digital_object_title_', with: "Digital Object Title #{uuid}"

  # Temporary guard until ANW-2772 adds lang description subrecord under all configurations
  add_lang_description('digital_object', language: 'English', script: 'Latin') if page.has_css?('#digital_object_lang_descriptions_')

  click_on 'Add Date'
  select 'Single', from: 'digital_object_dates__0__date_type_'
  fill_in 'digital_object_dates__0__begin_', with: '2000-01-01'
  check 'Publish' if publish

  click_on 'Save'

  expect(page).to have_css(
    '.alert.alert-success.with-hide-alert',
    text: "Digital Object Digital Object Title #{uuid} created"
  )
  @digital_object_id = current_url[%r{/digital_objects/(\d+)}, 1]
end

# rubocop:disable Metrics/AbcSize, Metrics/MethodLength

def create_resource_archival_object(uuid)
  within '#tree-toolbar' do
    click_on 'Add Child'
  end

  wait_for_tree_inline_new_form(form_prefix: 'archival_object')

  fill_in 'Title', with: "Archival Object #{uuid}"
  fill_in 'Component Unique Identifier', with: uuid
  select 'Class', from: 'Level of Description'
  check 'Publish?'
  check 'Restrictions Apply?'

  fill_in 'Repository Processing Note', with: "Repository Processing Note #{@uuid}"

  click_on 'Add Language of Materials'
  within '#archival_object_lang_materials_ li.sort-enabled.initialised' do
    fill_in 'Language', with: 'English'
    find('.typeahead.typeahead-long.dropdown-menu li.dropdown-item', exact_text: 'English', match: :first).click
    fill_in 'Script', with: 'adlam'
    find('.typeahead.typeahead-long.dropdown-menu li.dropdown-item', exact_text: 'Adlam', match: :first).click
  end

  click_on 'Add Date'
  within '#archival_object_dates_' do
    select 'Single', from: 'Type'
    fill_in 'Begin', with: '2020-01-01'
  end

  click_on 'Add Extent'
  fill_in 'Number', with: @uuid
  select 'Cassettes', from: 'archival_object_extents__0__extent_type_'

  click_on 'Add Agent Link'
  select 'Creator', from: 'archival_object_linked_agents__0__role_'
  fill_in 'archival_object_linked_agents__0__title_', with: "Accession #{@uuid} Agent Title"
  fill_in 'archival_object_linked_agents__0__relator_', with: 'annotator'
  dropdown_items = all('.typeahead.typeahead-long.dropdown-menu')
  dropdown_items.first.click
  fill_in 'token-input-archival_object_linked_agents__0__ref_', with: 'test_agent'
  dropdown_items = all('li.token-input-dropdown-item2')
  dropdown_items.first.click

  click_on 'Add Accession Link'
  fill_in 'token-input-archival_object_accession_links__0__ref_', with: 'test_accession'
  dropdown_items = all('li.token-input-dropdown-item2')
  dropdown_items.first.click

  click_on 'Add Subject'
  fill_in 'token-input-archival_object_subjects__0__ref_', with: 'test_subject'
  dropdown_items = all('li.token-input-dropdown-item2')
  dropdown_items.first.click

  click_on 'Add Note'
  note_type = find('#notes select')
  note_type.select 'Abstract'
  fill_in 'archival_object_notes__0__persistent_id_', with: "Persistent ID #{@uuid}"
  fill_in 'archival_object_notes__0__label_', with: "Label #{@uuid}"
  check 'archival_object_notes__0__publish_'
  page.execute_script("$('#archival_object_notes__0__content__0_').data('CodeMirror').setValue('Content #{@uuid}')")

  click_on 'Add External Document'
  fill_in 'archival_object_external_documents__0__title_', with: "External Document Title #{@uuid}"
  fill_in 'archival_object_external_documents__0__location_', with: "External Document Location #{@uuid}"
  check 'archival_object_external_documents__0__publish_'

  click_on 'Add Rights Statement'
  select 'Copyright', from: 'archival_object_rights_statements__0__rights_type_'
  fill_in 'archival_object_rights_statements__0__jurisdiction_', with: 'andorra'
  dropdown_items = all('.typeahead.typeahead-long.dropdown-menu')
  dropdown_items.first.click
  fill_in 'archival_object_rights_statements__0__start_date_', with: ORIGINAL_ACCESSION_RIGHTS_STATEMENT_START_DATE

  find('button', text: 'Save Archival Object', match: :first).click
  expect(page).to have_text "Archival Object Archival Object #{uuid} on Resource Resource #{uuid} created"

  @archival_object_id = extract_created_record_id('Archival Object')
end

# rubocop:enable Metrics/AbcSize, Metrics/MethodLength

def create_accession(uuid)
  visit "#{STAFF_URL}/accessions/new"

  fill_in 'accession_id_0_', with: "Accession #{@uuid}"
  fill_in 'Title', with: "Accession Title #{@uuid}"
  fill_in 'Accession Date', with: ORIGINAL_ACCESSION_DATE

  click_on 'Save'
  expect(page).to have_text "Accession Accession Title #{uuid} created"
end

def expect_record_to_be_in_search_results(search_term)
  fill_in 'global-search-box', with: search_term
  find('#global-search-button').click

  search_result_rows = all('#tabledSearchResults tbody tr')

  expect(search_result_rows.length).to eq 1
  expect(search_result_rows[0].text).to include search_term
end

def expect_record_to_not_be_in_search_results(search_term)
  fill_in 'global-search-box', with: search_term
  find('#global-search-button').click

  expect(page).to have_css('.alert.alert-info.with-hide-alert', text: 'No records found')
  expect(page).to have_no_css('#tabledSearchResults tbody tr')
end

def add_lang_description(record_type, language:, script:)
  within "##{record_type}_lang_descriptions_" do
    existing = all('li.sort-enabled.initialised')
    click_on 'Add Language of Description' if existing.empty? || !existing.last.find_field('Language').value.empty?

    within all('li.sort-enabled.initialised').last do
      fill_in 'Language', with: language
      find('.typeahead.typeahead-long.dropdown-menu li.dropdown-item', exact_text: language, match: :first).click
      expect(page).to have_css("##{record_type}_lang_descriptions_ .dropdown-item.active[data-value='#{language}']", visible: false)

      fill_in 'Script', with: script
      find('.typeahead.typeahead-long.dropdown-menu .dropdown-item', exact_text: script, match: :first).click
      expect(page).to have_css("##{record_type}_lang_descriptions_ .dropdown-item.active[data-value='#{script}']", visible: false)
    end
  end
end

def form_section(form_title)
  find('h3', text: form_title).find(:xpath, './ancestor::section[1]')
end

# Capybara retries an ambiguous match until the wait time runs out, so wait for any match and click without waiting
def click_on_string(string)
  first(:link_or_button, string)

  begin
    click_on string, wait: 0
  rescue Capybara::Ambiguous
    elements = all(:xpath, "//*[contains(text(), '#{string}')]")

    elements.first.click
  rescue Capybara::ElementNotFound
    click_on string
  end
end

# Also the path of the record's public interface page
def record_uri(type, id)
  "/repositories/#{@repository_id}/#{type}s/#{id}"
end

# Retypes the search until the indexer has caught up with a just-created record
def select_in_linker(token_input, text, attempts: 12)
  tries = 0

  loop do
    token_input.fill_in with: text
    break if page.has_css?('li.token-input-dropdown-item2', text:, wait: 5)

    tries += 1
    raise "'#{text}' was not found by the linker" if tries == attempts

    token_input.fill_in with: ''
    sleep 3
  end

  find('li.token-input-dropdown-item2', text:, match: :first).click
end

# href_matcher: a string or a matcher such as a_string_ending_with('/digital_objects/5')
def expect_link_with_href(href_matcher)
  hrefs = all('a', minimum: 1).map { |link| URI.decode_www_form_component(link[:href].to_s) }
  expect(hrefs).to include(href_matcher)
end

def add_file_version(form_prefix)
  section = find("##{form_prefix}_file_versions_")
  file_versions = "##{form_prefix}_file_versions_ .subrecord-form-list > li"
  # all waits for a first match by default, which a new record never has
  existing = all(file_versions, wait: 0).length

  section.find('button', text: 'Add File Version', match: :first).click

  all(file_versions, count: existing + 1).last
end

# The filtered results replace the current ones, which may already list the record
def submit_listing_filter(text)
  fill_in 'Filter by text', with: text
  find('.search-filter button').click
  expect(page).to have_css('.search-listing-filter .facet-selected', text:)
end

# Filters a browse listing, reloading it until the indexer has caught up with the record
def filter_listing_by_text(text, row_text: text)
  fill_in 'Filter by text', with: text
  find('#filter-text').send_keys(:enter)
  expect(page).to have_current_path(/[?&]q=/)

  retry_with_reload(attempts: 10, interval: 1) do
    expect(page).to have_css('#tabledSearchResults tbody tr', text: row_text, wait: 3)
  end
end

# For pages that only change on reload, e.g. public interface pages waiting for the indexer
def retry_with_reload(attempts: 20, interval: 3)
  tries = 0

  begin
    yield
  rescue RSpec::Expectations::ExpectationNotMetError, Capybara::ElementNotFound
    tries += 1
    raise if tries >= attempts

    sleep interval
    page.refresh
    retry
  end
end

# Tree loads/saves record-pane HTML with fetch. These helpers wait for the pane to finish
# loading and become interactable.
# form_prefix is the record type form id prefix (e.g. 'archival_object', 'digital_object_component').
def wait_for_tree_inline_edit_form(form_prefix:)
  explicit_form_id = "#{form_prefix}_form"
  form_context_id = "form_#{form_prefix}"
  pane = '#tree-record-pane'

  aggregate_failures do
    expect(page).to have_no_css("#{pane}.blocked")
    expect(page).to have_css(
      "#{pane} ##{explicit_form_id}[data-update-monitor-record-uri], " \
      "#{pane} ##{form_context_id}, #{pane} ##{explicit_form_id}"
    )
    expect(page).to have_css("#{pane} form[data-update-monitor-record-uri]")
  end
end

def wait_for_tree_inline_new_form(form_prefix:)
  form_id = "#{form_prefix}_form"
  form_context_id = "form_#{form_prefix}"
  pane = '#tree-record-pane'

  aggregate_failures do
    expect(page).to have_no_css("#{pane}.blocked")
    expect(page).to have_css(
      "#{pane} ##{form_id}, #{pane} ##{form_context_id}"
    )
  end
end

def wait_for_tree_pane_ready
  expect(page).to have_no_css('#tree-record-pane.blocked')
end

def wait_for_tree_reorder_idle
  expect(page).to have_no_css('#tree-container[data-reorder-move-in-flight]')
end

def wait_for_tree_auto_expand_toolbar_idle
  expect(page).to have_css(
    '.js-tree-toolbar-expand-mode:not(.disabled):not([disabled])'
  )
end

def wait_for_tree_auto_expand_mode_on
  aggregate_failures do
    expect(page).to have_css('#tree-container.expand-all')
    expect(page).to have_css('.js-tree-toolbar-expand-mode.btn-success')
  end
  wait_for_tree_auto_expand_toolbar_idle
end

def wait_for_tree_auto_expand_mode_off
  aggregate_failures do
    expect(page).to have_css('#tree-container:not(.expand-all)')
    expect(page).to have_no_css('.js-tree-toolbar-expand-mode.btn-success')
  end
  wait_for_tree_auto_expand_toolbar_idle
end

def wait_for_tree_collapsed
  expect(page).to have_no_css(
    '#tree-container li.node[aria-expanded="true"]:not(.root)'
  )
  wait_for_tree_auto_expand_toolbar_idle
end

def click_tree_toolbar_enable_auto_expand
  wait_for_tree_auto_expand_toolbar_idle
  return if page.has_css?('#tree-container.expand-all', wait: 0)

  find('.js-tree-toolbar-expand-mode').click
  wait_for_tree_auto_expand_mode_on
end

def click_tree_toolbar_disable_auto_expand
  wait_for_tree_auto_expand_toolbar_idle
  return unless page.has_css?('#tree-container.expand-all', wait: 0)

  find('.js-tree-toolbar-expand-mode').click
  wait_for_tree_auto_expand_mode_off
end

def click_tree_toolbar_collapse_tree
  find('.js-tree-toolbar-collapse-tree').click
  wait_for_tree_auto_expand_mode_off
  wait_for_tree_collapsed
end

TREE_TOOLBAR_CLICK_LABELS = [
  'Add Child',
  'Add Sibling',
  'Add Duplicate',
  'Auto-Expand All',
  'Disable Auto-Expand',
  'Collapse Tree'
].freeze

# Clicks a known Tree toolbar control with fetch/DOM-aware waits.
def click_tree_toolbar_button(label)
  case label
  when 'Auto-Expand All'
    click_tree_toolbar_enable_auto_expand
  when 'Disable Auto-Expand'
    click_tree_toolbar_disable_auto_expand
  when 'Collapse Tree'
    click_tree_toolbar_collapse_tree
  when 'Add Child', 'Add Sibling', 'Add Duplicate'
    within '#tree-toolbar' do
      click_on_string label
    end

    child_type = find('#tree-component', visible: :all)['data-child-type']
    wait_for_tree_inline_new_form(form_prefix: child_type) if child_type
  end
end

def tree_toolbar_click?(label)
  TREE_TOOLBAR_CLICK_LABELS.include?(label) &&
    page.has_css?('#tree-toolbar', visible: :all, wait: 0)
end

def saved_digital_object_component_id_from_pane
  within('#tree-record-pane') do
    find('#uri', visible: :all).value.split('/').last
  end
end

def wait_for_digital_object_component_create_settled
  wait_for_tree_pane_ready
  expect(page).to have_no_css(
    '#tree-container li.js-tree-synthetic-new',
    visible: :all
  )
  @created_record_id = saved_digital_object_component_id_from_pane
end

# Tree RDE silently no-ops until a current tree node with data-uri exists.
def wait_for_tree_ready_for_rde
  aggregate_failures do
    expect(page).to have_css(
      '#tree-container li.node.current[data-uri]',
      visible: true
    )
    expect(page).to have_css(
      '#tree-toolbar .js-tree-toolbar-rde:not(.disabled)',
      visible: true
    )
    expect(page).to have_css('#tree-record-pane:not(.blocked)')
  end
end

def open_rapid_data_entry_modal
  wait_for_tree_ready_for_rde

  within '#tree-toolbar' do
    find('.js-tree-toolbar-rde:not(.disabled)', visible: true).click
  end

  aggregate_failures do
    expect(page).to have_css('#rapidDataEntryModal', visible: true)
    expect(page).to have_css('#rapidDataEntryModal #rde_form', visible: true)
    expect(page).to have_css('#rapidDataEntryModal #rdeTable', visible: true)
  end
end

# @param label [String] value for the new component Label field
# @param action [Symbol] :child (Add Child) or :sibling (Add Sibling)
def add_digital_object_component_via_toolbar(label, action: :child)
  button_selector = case action
                    when :child then '.js-tree-toolbar-add-child'
                    when :sibling then '.js-tree-toolbar-add-sibling'
                    else raise ArgumentError, "unsupported action: #{action.inspect}"
                    end
  find("#{button_selector}:not(.disabled)").click
  wait_for_tree_inline_new_form(form_prefix: 'digital_object_component')

  fill_in 'Label', with: label
  click_on 'Save'

  expect(page).to have_css('.alert.alert-success', text: /Digital Object Component .*created/i)

  wait_for_tree_pane_ready
  component_id = saved_digital_object_component_id_from_pane
  expect(page).to have_css("#digital_object_component_#{component_id}.current")
  component_id
end

def select_digital_object_root_in_tree
  within '#tree-container' do
    find("#digital_object_#{@digital_object_id} > .node-row a.record-title", match: :first).click
  end

  expect(page).to have_css("#digital_object_#{@digital_object_id}.current")
  wait_for_tree_pane_ready
end

def select_digital_object_component_in_tree(component_id, label: nil)
  row_title_selector = "#digital_object_component_#{component_id} > .node-row a.record-title"

  within '#tree-container' do
    if label
      find(row_title_selector, text: label).click
    else
      find(row_title_selector, match: :first).click
    end
  end

  expect(page).to have_css("#digital_object_component_#{component_id}.current")
  wait_for_tree_pane_ready
end

def digital_object_root_child_component_nodes
  all(
    "#tree-container #digital_object_#{@digital_object_id} > ol.node-children > li.node",
    minimum: 0
  )
end

# @param component_ids [Array<Integer, String>] numeric component ids in expected DOM order
def expect_digital_object_root_child_order(*component_ids)
  wait_for_tree_reorder_idle

  expected_dom_ids = component_ids.map { |id| "digital_object_component_#{id}" }
  root_children_selector =
    "#tree-container #digital_object_#{@digital_object_id} > ol.node-children > li.node"

  expect(page).to have_css(root_children_selector, count: expected_dom_ids.length)

  actual_dom_ids = digital_object_root_child_component_nodes.map { |node| node[:id] }
  expect(actual_dom_ids).to eq expected_dom_ids
end

def extract_created_record_id(string)
  return current_url.split(':archival_object_').pop if string.include?('Archival Object')

  return current_url.split(':digital_object_component_').pop if string.include?('Digital Object Component')

  current_url.split(':digital_object_').pop if string.include?('Digital Object')
end

def expect_form_values(form_values_table)
  sleep 2

  aggregate_failures do
    form_values_table.hashes.each do |row|
      section_title = find('h3', text: row['form_section'], match: :first)
      section = section_title.ancestor('section', match: :first)
      expect(section[:id]).to_not eq nil

      within section do
        expect(page).to have_field(row['form_field'], with: /#{Regexp.quote(row['form_value'])}/i)
      end
    end
  end
end

# The panel lists the record's top containers from the search index, so wait until the
# index matches the search params, then reload.
def open_top_container_management_panel(search_params = {})
  button = '.access-top-containers-btn'

  expect(page).to have_css(button, visible: :all)
  count_script = <<~JS
    const [btn, searchParams, done] = arguments;
    $.getJSON(AS.app_prefix('top_containers/access_top_containers'), {
      ...searchParams,
      record_uri: btn.dataset.recordUri,
      record_type: btn.dataset.recordType,
      count_only: true,
    }).then((data) => done({ count: data.count }), (xhr) => done({ status: xhr.status }));
  JS
  deadline = Time.now + 90
  loop do
    result = begin
      page.evaluate_async_script(count_script, find(button, visible: :all), search_params)
    rescue Selenium::WebDriver::Error::ScriptTimeoutError
      {}
    end
    raise "Top container count request failed with HTTP #{result['status']}" if result['status'].to_i.positive?
    break if result['count'].to_i.positive?
    raise "Top containers of the record matching #{search_params} were not indexed in time" if Time.now > deadline

    sleep 2
  end
  page.refresh

  within '#other-dropdown' do
    find('.dropdown-toggle').click
  end

  find(button).click
end
