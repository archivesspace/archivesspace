# frozen_string_literal: true

Given 'a Subject has been created' do
  visit "#{STAFF_URL}/subjects/new"

  fill_in 'subject_terms__0__term_', with: "subject_term_#{@uuid}"
  select 'Art & Architecture Thesaurus', from: 'subject_source_'
  select 'Cultural context', from: 'subject_terms__0__term_type_'

  @subject_number_of_external_documents = 0

  click_on 'Save Subject', match: :first
  expect(page).to have_selector('h2', visible: true, text: "subject_term_#{@uuid}")
  expect_subject_saved

  uri_parts = current_url.split('/')
  uri_parts.pop
  @subject_id = uri_parts.pop
end

Then 'the two Subjects are displayed sorted by ascending identifier' do
  expect(page).to have_css('#tabledSearchResults tbody tr:first-child', text: @accession_b_uuid)
  expect(page).to have_css('#tabledSearchResults tbody tr:last-child', text: @accession_a_uuid)
end

Then 'the two Subjects are displayed sorted by ascending level' do
  expect(page).to have_css('#tabledSearchResults tbody tr:first-child', text: @accession_b_uuid)
  expect(page).to have_css('#tabledSearchResults tbody tr:last-child', text: @accession_a_uuid)
end

When 'the user filters by text with the Subject term' do
  filter_listing_by_text("subject_term_#{@uuid}", row_text: @uuid)
end

Given 'two Subjects have been created with a common keyword in their term' do
  @shared_subject_uuid = SecureRandom.uuid
  @subject_a_uuid = SecureRandom.uuid
  @subject_b_uuid = SecureRandom.uuid

  visit "#{STAFF_URL}/subjects/new"
  fill_in 'subject_terms__0__term_', with: "Subject A #{@subject_a_uuid} #{@shared_subject_uuid}"
  select 'Art & Architecture Thesaurus', from: 'subject_source_'
  select 'Cultural context', from: 'subject_terms__0__term_type_'
  click_on 'Save Subject', match: :first
  expect(page).to have_selector('h2', visible: true, text: "Subject A #{@subject_a_uuid} #{@shared_subject_uuid}")

  expect_subject_saved
  uri_parts = current_url.split('/')
  uri_parts.pop
  @subject_a_id = uri_parts.pop

  # create_time and user_mtime have whole-second precision: equal values leave the date sorts to index order
  sleep 1

  visit "#{STAFF_URL}/subjects/new"
  fill_in 'subject_terms__0__term_', with: "Subject B #{@subject_b_uuid} #{@shared_subject_uuid}"
  select 'Art & Architecture Thesaurus', from: 'subject_source_'
  select 'Cultural context', from: 'subject_terms__0__term_type_'
  click_on 'Save Subject', match: :first
  expect(page).to have_selector('h2', visible: true, text: "Subject B #{@subject_b_uuid} #{@shared_subject_uuid}")
  expect_subject_saved
  uri_parts = current_url.split('/')
  uri_parts.pop
  @subject_b_id = uri_parts.pop
end

Then 'the Subject is in the search results' do
  expect(page).to have_css('tr', text: @uuid)
end

Then 'the two Subjects are displayed sorted by descending title' do
  expect(page).to have_css('#tabledSearchResults tbody tr:first-child', text: @subject_b_uuid)
  expect(page).to have_css('#tabledSearchResults tbody tr:last-child', text: @subject_a_uuid)
end

Then 'the Subject view page is displayed' do
  expect(find('h2').text).to eq "subject_term_#{@uuid} Subject"
  expect(current_url).to eq "#{STAFF_URL}/subjects/#{@subject_id}"
end

Given 'the two Subjects are displayed sorted by ascending term' do
  visit "#{STAFF_URL}/subjects"

  fill_in 'filter-text', with: @shared_subject_uuid

  within '.search-filter' do
    find('button').click
  end

  expect(page).to have_css('#tabledSearchResults tbody tr:first-child', text: @subject_a_uuid)
  expect(page).to have_css('#tabledSearchResults tbody tr:last-child', text: @subject_b_uuid)
end

Then 'the two Subjects are displayed sorted by descending term' do
  expect(page).to have_css('#tabledSearchResults tbody tr:first-child', text: @subject_b_uuid)
  expect(page).to have_css('#tabledSearchResults tbody tr:last-child', text: @subject_a_uuid)
end

Then 'the two Subjects are displayed sorted by ascending created date' do
  expect(page).to have_css('#tabledSearchResults tbody tr:first-child', text: @subject_a_uuid)
  expect(page).to have_css('#tabledSearchResults tbody tr:last-child', text: @subject_b_uuid)
end

Then 'the two Subjects are displayed sorted by ascending modified date' do
  expect(page).to have_css('#tabledSearchResults tbody tr:first-child', text: @subject_a_uuid)
  expect(page).to have_css('#tabledSearchResults tbody tr:last-child', text: @subject_b_uuid)
end

# The Subject Created message can be lost when the term typeahead's request overlaps the save
def expect_subject_saved
  expect(page).to have_current_path(%r{/subjects/\d+/edit})
end
