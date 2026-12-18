# frozen_string_literal: true

ADD_LANG_DESCRIPTION_NOTE = 'Add Language of Description Note'

def lang_description_entry(position)
  find(:xpath, "//*[@id='resource_lang_descriptions__#{position - 1}__language_']/ancestor::li[1]", visible: :all)
end

def lang_description_note_content_selector(position)
  "textarea#resource_lang_descriptions__#{position - 1}__notes__0__content__0_"
end

When 'the user adds the note {string} to Language of Description {int}' do |content, position|
  within lang_description_entry(position) do
    click_on ADD_LANG_DESCRIPTION_NOTE
  end

  content_selector = lang_description_note_content_selector(position)
  expect(page).to have_css(content_selector, visible: :all)
  page.execute_script("$('#{content_selector}').data('CodeMirror').setValue(#{content.to_json})")
end

When 'the user removes the note from Language of Description {int}' do |position|
  within lang_description_entry(position) do
    find('.notes-form .subrecord-form-remove', match: :first).click
  end

  expect(page).to have_text 'Confirm Removal'
end

When 'the user switches the Current Language to {string}' do |language|
  click_on 'Current Language'
  within '#language-of-description-dropdown' do
    find('label', text: language).click
  end

  expect(page).to have_current_path(/language_of_description=/)
end

Then 'Language of Description {int} has the note {string}' do |position, content|
  expect(find(lang_description_note_content_selector(position), visible: :all).value).to eq content
end

Then 'the {string} button of Language of Description {int} is disabled' do |button_text, position|
  within lang_description_entry(position) do
    expect(page).to have_button(button_text, disabled: true)
  end
end

Then 'the {string} button of Language of Description {int} is enabled' do |button_text, position|
  within lang_description_entry(position) do
    expect(page).to have_button(button_text, disabled: false)
  end
end

Then 'the user sees the Language of Description note {string}' do |content|
  expect(find('#resource_lang_descriptions_')).to have_text(:all, content)
end
