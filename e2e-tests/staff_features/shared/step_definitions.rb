# frozen_string_literal: true

Before do
  @uuid = SecureRandom.uuid
end

Given 'an administrator user is logged in' do
  login_admin

  ensure_test_records_exist
end

Given 'an archivist user is logged in' do
  login_archivist
end

Given 'a Repository with name {string} has been created' do |repository_name|
  visit "#{STAFF_URL}/repositories"

  fill_in 'filter-text', with: repository_name

  within '.search-filter' do
    find('button').click
  end

  expect(page).to have_current_path(/[?&]q=/)
  expect(page).to have_css('#tabledSearchResults tbody tr, .alert.alert-info.with-hide-alert')
  next if page.has_css?('tr', text: repository_name, wait: 0)

  visit "#{STAFF_URL}/repositories/new"
  fill_in 'Repository Short Name', with: repository_name
  fill_in 'Repository Name', with: repository_name

  save_new_record_form
end

When 'the user selects {string} as the current repository' do |repository_name|
  click_on 'Select Repository'

  within '.dropdown-menu' do
    find('select').select repository_name

    click_on 'Select Repository'
  end

  expect(page).to have_text "The Repository #{repository_name} is now active"
end

When 'the user clicks on {string}' do |string|
  if tree_toolbar_click?(string)
    click_tree_toolbar_button(string)
  else
    click_on_string string

    if [
      "resources/#{@resource_id}/edit",
      "digital_objects/#{@digital_object_id}/edit",
      'merge_selector',
      'defaults'
    ].any? { |s| current_url.include?(s) }
      sleep 2
      wait_for_tree_pane_ready
    end
  end
end

When 'the user hovers on {string} in the dropdown menu' do |string|
  within '.dropdown-menu' do
    element = find(:xpath, "//button[contains(text(), '#{string}')] | //a[contains(text(), '#{string}')]", match: :first)

    element.hover
  end
end

When 'the user clicks on {string} in the record toolbar' do |string|
  within '.record-toolbar' do
    click_on_string string
  end
end

When 'the user clicks on {string} in the modal' do |string|
  within '.modal-content' do
    click_on_string string
  end
end

When 'the user clicks on {string} in the transfer form' do |string|
  dropdown_menu = find('.transfer-form')

  within dropdown_menu do
    click_on_string string
  end
end

When 'the user clicks on {string} in the dropdown menu' do |string|
  dropdown_menu = find('.dropdown-menu', match: :first)

  within dropdown_menu do
    elements = dropdown_menu.all(:xpath, ".//*[contains(text(), '#{string}')]")

    elements.each do |element|
      if %w[button a span].include?(element.tag_name) && element.text == string
        element.click
        break
      end
    end
  end
end

When 'the user clicks on {string} in the spawn dropdown menu' do |string|
  within '#spawn-dropdown' do
    click_on_string string
  end
end

When 'the user clicks on the first dropdown in the {string} form' do |form_title|
  section_title = find('h3', text: form_title)
  section = section_title.ancestor('section')
  expect(section[:id]).to_not eq nil

  within "##{section[:id]}" do
    find('.input-group-append .dropdown-toggle', match: :first).click
  end
end

When 'the user clicks on the last dropdown in the {string} form' do |form_title|
  section_title = find('h3', text: form_title)
  section = section_title.ancestor('section')
  expect(section[:id]).to_not eq nil

  within "##{section[:id]}" do
    all('.input-group-append .dropdown-toggle').last.click
  end
end

When 'the user clicks on {string} in the {string} form' do |string, form_title|
  section_title = find('h3', text: form_title)
  section = section_title.ancestor('section')
  expect(section[:id]).to_not eq nil

  within "##{section[:id]}" do
    click_on string
  end
end

When 'the user clicks on {string} in the dropdown menu in the {string} form' do |string, form_title|
  section_title = find('h3', text: form_title)
  section = section_title.ancestor('section')
  expect(section[:id]).to_not eq nil

  within "##{section[:id]}" do
    within '.dropdown-menu' do
      click_on string
    end
  end
end

When 'the user fills in {string}' do |label|
  @uuid = SecureRandom.uuid if @uuid.nil?

  fill_in label, with: @uuid, match: :first
end

When 'the user fills in {string} in the modal' do |label|
  within '.modal-content' do
    fill_in label, with: SecureRandom.uuid, match: :first
  end
end

When 'the user clears the {string} field' do |label|
  fill_in label, with: '', match: :first
end

When 'the user fills in {string} with {string}' do |label, value|
  fill_in label, with: value, match: :first
end

When 'the user fills in {string} with {string} in the modal' do |label, value|
  within '.modal-content' do
    fill_in label, with: value, match: :first
  end
end

When 'the user fills in {string} with a unique identifier in the modal' do |label|
  within '.modal-content' do
    fill_in label, with: @uuid, match: :first
  end
end

When 'the user clicks on remove icon in the {string} form' do |form_title|
  section_title = find('h3', text: form_title)
  section_id = section_title.ancestor('section')[:id]
  expect(section_id).to_not eq nil

  expect(page).to have_css("##{section_id} .subrecord-form-remove", wait: 10)

  within "##{section_id}" do
    find('.subrecord-form-remove', match: :first).click
  end

  expect(page).to have_text 'Confirm Removal'
end

When 'the user fills in {string} with {string} in the {string} form' do |label, value, form_title|
  section_title = find('h3', text: form_title)
  section = section_title.ancestor('section', match: :first)
  expect(section[:id]).to_not eq nil

  within section do
    if form_title == 'Dates'
      within 'li.sort-enabled.initialised' do
        fill_in label, with: value
      end
    else
      fill_in label, with: value
    end
  end
end

When 'the user fills in {string} in the {string} form' do |label, form_title|
  section_title = find('h3', text: form_title)
  section = section_title.ancestor('section', match: :first)
  expect(section[:id]).to_not eq nil

  within section do
    fill_in label, with: @uuid
  end
end

When 'the user fills in {string} with {string} and selects {string} in the {string} form' do |label, value, selected_value, form_title|
  section_title = find('h3', text: form_title)
  section = section_title.ancestor('section')
  expect(section[:id]).to_not eq nil

  within section do
    fill_in label, with: value

    dropdown_items = all('li.dropdown-item a', text: selected_value).select do |entry|
      entry.text == selected_value
    end

    expect(dropdown_items.length).to eq 1
    expect(dropdown_items[0].text).to eq selected_value
    dropdown_items[0].click
  end
end

When 'the user selects {string} from {string}' do |option, label|
  select option, from: label, match: :first
end

When 'the user selects {string} in the modal' do |select_option|
  within '.modal-content' do
    find('#label').select select_option
  end
end

When 'the user selects {string} from {string} in the modal' do |option, label|
  within '.modal-content' do
    select option, from: label
  end
end

When 'the user selects {string} from {string} in the {string} form' do |option, label, form_title|
  section_title = find('h3', text: form_title)
  section = section_title.ancestor('section')
  expect(section[:id]).to_not eq nil

  within section do
    select option, from: label
  end
end

When 'the user checks {string}' do |label|
  check label, match: :first
end

When 'the user unchecks {string}' do |label|
  uncheck label, match: :first
end

When 'the user changes the {string} field to {string}' do |field, value|
  field = find_field(field, match: :first)

  if field.tag_name == 'select'
    field.select value.strip
  else
    field.fill_in with: value
  end
end

When 'the user changes the {string} field' do |field|
  fill_in field, with: SecureRandom.uuid, match: :first
end

Then('the {string} created message is displayed') do |string|
  expect(page).to have_css('.alert.alert-success.with-hide-alert', text: /^#{Regexp.quote(string)}.*created.*$/i)

  @created_record_id = extract_created_record_id(string)
end

Then('the {string} updated message is displayed') do |string|
  expect(page).to have_css('.alert.alert-success', text: /^#{Regexp.quote(string)}.*updated.*$/i)
end

Then('the {string} saved message is displayed') do |string|
  expect(page).to have_css('.alert.alert-success.with-hide-alert', text: /^#{Regexp.quote(string)}.*saved.*$/i)
end

Then('the {string} deleted message is displayed') do |string|
  expect(page).to have_css('.alert.alert-success.with-hide-alert', text: /^#{Regexp.quote(string)}.*deleted.*$/i)
end

Then('the {string} published message is displayed') do |string|
  expect(page).to have_css('.alert.alert-success.with-hide-alert', text: /#{string} .* subrecords and components have been published.*$/i)
end

Then('the {string} unpublished message is displayed') do |string|
  expect(page).to have_css('.alert.alert-success.with-hide-alert', text: /#{string} .* subrecords and components have been unpublished.*$/i)
end

Then('the {string} merged message is displayed') do |string|
  expect(page).to have_css('.alert.alert-success.with-hide-alert', text: /^#{Regexp.quote(string)}.*merged.*$/i)
end

Then 'the following message is displayed' do |messages|
  messages.raw.each do |message|
    expect(page).to have_text message[0]
  end
end

Then('the {string} duplicated message is displayed') do |string|
  expect(page).to have_css('.alert.alert-success.with-hide-alert', text: /^#{Regexp.quote(string)}.*duplicated.*$/i)
end

Then 'only the following info message is displayed' do |messages|
  expect(messages.raw.length).to eq 1

  messages.raw.each do |message|
    expect(page).to have_text message[0]
  end
end

Then 'the following error messages are displayed' do |messages|
  messages.raw.each do |message|
    expect(page).to have_text message[0]
  end
end

Then 'the following error message is displayed' do |messages|
  expect(messages.raw.length).to eq 1

  messages.raw.each do |message|
    expect(page).to have_text message[0]
  end
end

Then 'the following error messages are displayed in the modal' do |messages|
  within '.modal-content' do
    messages.raw.each do |message|
      expect(page).to have_text message[0]
    end
  end
end

Then 'the {string} has value {string}' do |label, value|
  expect(page).to have_field(label, with: value)
end

Then 'the {string} has a unique value' do |label|
  expect(page).to have_field(label, with: @uuid, match: :first)
end

Then 'the {string} has selected value {string}' do |label, value|
  expect(page).to have_select(label, selected: value)
end

Then 'the {string} is checked' do |label|
  expect(page).to have_field(label, checked: true)
end

Then 'only the following error message is displayed' do |messages|
  expect(messages.raw.length).to eq 1

  messages.raw.each do |message|
    expect(page).to have_text message[0]
  end
end

Then 'the {string} section is displayed' do |section_heading|
  expect(all('section > h3').map(&:text)).to include(section_heading)
end

Given 'the Pre-populate Records option is checked in Repository Preferences' do
  visit "#{STAFF_URL}/repositories/new"

  fill_in 'repository_repository__repo_code_', with: "repository_test_default_values_#{@uuid}"
  fill_in 'repository_repository__name_', with: "Repository Test Default Values #{@uuid}"
  check('repository_repository__publish_')
  click_on 'Save'

  expect(page).to have_css('.alert.alert-success', text: 'Repository Created')

  visit STAFF_URL

  click_on 'Select Repository'
  within '.dropdown-menu' do
    find('select').select "repository_test_default_values_#{@uuid}"

    click_on 'Select Repository'
  end

  expect(page).to have_text "The Repository repository_test_default_values_#{@uuid} is now active"

  find('#user-menu-dropdown').click
  within '.dropdown-menu' do
    click_on 'Repository Preferences (admin)'
  end
  uncheck('Pre-populate Records?')
  click_on 'Save'
  sleep 3

  check('Pre-populate Records?')
  click_on 'Save'
  sleep 3

  check('Include Unpublished Records in Exports?')
  click_on 'Save'
  sleep 3

  uncheck('Include Unpublished Records in Exports?')
  click_on 'Save'
  sleep 3 # update the preferences two times to ensure that REFRESH_PREFERENCES notification reaches SUI

  expect(page).to have_css('.alert.alert-success.with-hide-alert', text: 'Preferences updated')
  expect(page).to have_checked_field('preference_defaults__default_values_')
end

When 'the user clears {string} in the {string} form' do |label, form_title|
  section_title = find('h3', text: form_title)
  section = section_title.ancestor('section')
  expect(section[:id]).to_not eq nil

  within section do
    select '', from: label
  end
end

When 'the user clicks on the dropdown in the merge dropdown form' do
  within '#merge-dropdown .dropdown-menu.merge-form' do
    find('.btn.btn-default.dropdown-toggle').click
  end
end

When 'the user clicks on {string} in the merge dropdown form' do |string|
  within '#merge-dropdown .dropdown-menu.merge-form' do
    click_on string
  end
end

Then 'the button has text {string}' do |text|
  expect(page).to have_text text
end

When 'the user clicks on the gear icon' do
  within '.repo-container' do
    find('.btn.btn-default.navbar-btn.dropdown-toggle').click
  end
end

When 'the user selects {string} from {string} in the first row of the Rapid Data Entry table' do |option, label|
  table_header_cells = all('.fieldset-labels .kiketable-th-text')

  label_position = 0
  table_header_cells.each_with_index do |header, index|
    label_position = index if header.text == label
  end

  label_position += 1
  expect(label_position).to_not eq 0

  table_field_cells = all('#rdeTable tbody td')
  field_cell = table_field_cells[label_position]
  field_cell_select = field_cell.find('select')
  field_cell_select.select option
end

When 'the user fills in {string} with {string} in the first row of the Rapid Data Entry table' do |label, value|
  table_header_cells = all('.fieldset-labels .kiketable-th-text')

  label_position = 0
  table_header_cells.each_with_index do |header, index|
    label_position = index if header.text == label
  end

  label_position += 1
  expect(label_position).to_not eq 0

  table_field_cells = all('#rdeTable tbody td')
  field_cell = table_field_cells[label_position]
  field_cell_input = field_cell.find('input')
  field_cell_input.fill_in with: value
end

When 'the user unchecks the {string} checkbox in the dropdown menu' do |label|
  uncheck label
end

Then 'the {string} column is no longer visible in the Rapid Data Entry table' do |string|
  expect(page).to_not have_css('.fieldset-label.sticky.kiketable-th', text: string)
end

Then 'a new row with the following data is added to the Rapid Data Entry table' do |form_values_table|
  table_header_cells = all('.fieldset-labels .kiketable-th-text')
  table_field_rows = all('#rdeTable tbody tr')

  expect(table_field_rows.length).to eq 2

  form_values_hash = form_values_table.rows_hash
  form_values_hash.each do |field, value|
    field_position = 0
    table_header_cells.each_with_index do |header, index|
      field_position = index if header.text == field
    end
    field_position += 1
    expect(field_position).to_not eq 0

    table_field_cells = table_field_rows[1].all('td')
    field_cell = table_field_cells[field_position]

    expect(field_cell.find('input, select, textarea').value.downcase.gsub(' ', '_')).to eq value.downcase.gsub(' ', '_')
  end
end

Given 'a Rapid Data Entry template has been created' do
  click_on 'Rapid Data Entry'
  click_on 'Save as Template'
  fill_in 'Template name', with: "RDE Template  #{@uuid}"
  click_on 'Save Template'
end

When 'the user checks the created Rapid Data Entry template' do
  find('label', text: "RDE Template #{@uuid}").click
end

Then 'the {string} button is enabled' do |text|
  buttons = all('button', text: text)

  buttons.each do |button|
    expect(button.disabled?).to eq false
  end
end

Then 'the {string} button is disabled' do |text|
  buttons = all('button', text: text)

  buttons.each do |button|
    expect(button.disabled?).to eq true
  end
end

Then 'the {string} button is disabled in the modal' do |text|
  within '.modal-content' do
    expect(find('button', text: text).disabled?).to eq true
  end
end

Then 'the {string} button is enabled in the modal' do |text|
  within '.modal-content' do
    expect(find('button', text: text).disabled?).to eq false
  end
end

Then 'the {string} field is enabled' do |label|
  expect(find_field(label, disabled: :all).disabled?).to eq false
end

Then 'the {string} field is disabled' do |label|
  expect(find_field(label, disabled: :all).disabled?).to eq true
end

When 'the user selects the first top container' do
  within '#bulk_operation_results tbody' do
    find('input[type="checkbox"]', match: :first).click
  end
end

When 'the user clicks on {string} that opens in a new tab' do |text|
  @new_window = window_opened_by do
    click_on text
  end
end

Then 'the {string} button is present in the new tab' do |text|
  within_window @new_window do
    expect(page).to have_selector('button', text: text)
  end
end

Then 'the {string} button is not present in the new tab' do |text|
  within_window @new_window do
    expect(page).not_to have_selector('button', text: text)
  end
end

Then 'the {string} link is visible' do |link_text|
  expect(page).to have_link(link_text, visible: true)
end

Then 'the {string} link is not visible' do |link_text|
  expect(page).not_to have_link(link_text)
end

Then 'the {string} button is not present on the page' do |string|
  expect(page).to_not have_selector('button', text: string)
end

When 'the user checks {string} in the LCNAF Import form' do |string|
  elements = all(:css, "div[class*='radio']")

  elements.each do |element|
    element.find('input').click if element.text == string
  end
end

When 'the user selects the first LCNAF importer search result' do
  find('#results div.lcnaf-result button', match: :first).click
end

Then 'the {string} record is listed in the New & Modified Records form' do |record|
  visit current_url
  expect(find('#generated_uris .subrecord-form-fields').text).to include record
end

Then 'the {string} page is displayed' do |string|
  tries = 0

  loop do
    expect(find('h2').text).to start_with string

    break
  rescue RSpec::Expectations::ExpectationNotMetError => e
    tries += 1
    sleep 3

    raise e if tries == 5
  end
end

def mlc_preview_field_group(record_type, field)
  find("label[for*='#{record_type}_#{field}_']").ancestor('.form-group')
end

def mlc_preview(record_type, field)
  mlc_preview_field_group(record_type, field).find('details.mlc-preview')
end

Then('the user sees the MLC default language preview below the {string} {string} field') do |record_type, field|
  field_group = mlc_preview_field_group(record_type, field)
  expect(field_group).to have_xpath(".//textarea/following-sibling::details[contains(@class, 'mlc-preview')]")
end

Then('the user should not see the MLC default language preview below the {string} {string} field') do |record_type, field|
  # Blank fields are not rendered in view mode, so there is no preview to check for
  next unless page.has_css?("label[for*='#{record_type}_#{field}_']")

  expect(mlc_preview_field_group(record_type, field)).not_to have_css('details.mlc-preview', visible: :all)
end

When('the user clicks the MLC default language preview toggle below the {string} {string} field') do |record_type, field|
  mlc_preview(record_type, field).find('summary').click
end

When('the user clicks the copy button in the MLC default language preview below the {string} {string} field') do |record_type, field|
  mlc_preview(record_type, field).find('button.mlc-preview__copy').click
end

Then('the MLC default language preview below the {string} {string} field shows {string}') do |record_type, field, text|
  expect(mlc_preview(record_type, field)).to have_css('summary', text: text)
end

Then('the MLC default language preview content below the {string} {string} field is visible') do |record_type, field|
  expect(mlc_preview(record_type, field)).to have_css('.mlc-preview__content', visible: true)
end

Then('the MLC default language preview content below the {string} {string} field is hidden') do |record_type, field|
  expect(mlc_preview(record_type, field)).to have_css('.mlc-preview__content', visible: :hidden)
end

Then('the copy button in the MLC default language preview below the {string} {string} field shows {string}') do |record_type, field, text|
  expect(mlc_preview(record_type, field)).to have_css('button.mlc-preview__copy', exact_text: text)
end

Then('the user sees a globe icon on the {string} {string} label') do |record_type, field|
  label = find("label[for*='#{record_type}_#{field}']")
  expect(label).to have_css('span.glyphicon-globe')
end

Then('the user should not see a globe icon on the {string} {string} label') do |record_type, field|
  if page.has_css?("label[for*='#{record_type}_#{field}']")
    label = find("label[for*='#{record_type}_#{field}']")
    expect(label).not_to have_css('span.glyphicon-globe')
  else
    # field is blank and not rendered in view mode, so no preview to check for
    true
  end
end

When('the user opens the Current Language dropdown') do
  find('#language-of-description-dropdown .dropdown-toggle').click
end

When('the user switches the Current Language to {string}') do |language|
  within '#language-of-description-dropdown' do
    find('.dropdown-toggle').click
    find('label', text: language).click
  end

  expect(page).to have_current_path(/language_of_description=/)
end

Then('the Current Language dropdown shows {string}') do |language|
  expect(page).to have_css('#language-of-description-dropdown .dropdown-toggle', text: language)
end

Then('the user sees the {string} option in the Current Language dropdown') do |option|
  expect(find('#language-of-description-dropdown .dropdown-menu')).to have_css('span', text: option)
end

Then('the user should see language badges on all subrecords') do
  subrecords = page.all(:xpath, '//section[contains(@class, "subrecord-form") and not(ancestor::section[contains(@class, "subrecord-form")])]')
  expect(subrecords).not_to be_empty
  subrecords.each { |s| expect(s).to have_css('.mlc-badge', visible: true) }
end

Then('the user should not see a language badge') do
  expect(page).to have_no_css('.mlc-badge', visible: true)
end

Then('the user should not see the Current Language dropdown') do
  expect(page).to have_no_css('#language-of-description-dropdown')
end
