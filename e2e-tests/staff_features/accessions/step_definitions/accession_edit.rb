# frozen_string_literal: true

Given 'the Accession appears in the search results list' do
  visit "#{STAFF_URL}/accessions"

  fill_in 'filter-text', with: @uuid

  within '.search-filter' do
    find('button').click
  end

  search_result_rows = all('#tabledSearchResults tbody tr')
  expect(search_result_rows.length).to eq 1

  within search_result_rows[0] do
    element = find('a', text: 'Edit')

    @accession_id = URI.decode_www_form_component(element[:href]).split('/').pop
  end
end

Given 'the Accession is opened in the view mode' do
  visit "#{STAFF_URL}/accessions"

  fill_in 'filter-text', with: @uuid

  within '.search-filter' do
    find('button').click
  end

  search_result_rows = all('#tabledSearchResults tbody tr')
  expect(search_result_rows.length).to eq 1

  within search_result_rows[0] do
    element = find('a', text: 'View')

    @accession_id = URI.decode_www_form_component(element[:href]).split('/').pop
  end

  click_on 'View'
end

Then 'the Accession is updated with the new {string} as {string}' do |field, value|
  fill_in field, with: value
end

Then 'the Accession is opened in the edit mode' do
  uri = current_url.split('/')

  action = uri.pop
  accession_id = uri.pop

  expect(action).to eq 'edit'
  expect(accession_id).to eq @accession_id
end

Then 'the field {string} has value {string}' do |field, value|
  element = find_field(field, match: :first)

  expect(element.value.downcase.gsub(' ', '_')).to eq value.downcase.gsub(' ', '_')
end

Then 'the Accession Title field has the original value' do
  visit "#{STAFF_URL}/accessions/#{@accession_id}/edit"

  expect(page).to have_field('Title', with: "Accession Title #{@uuid}")
end

Then 'the Accession Date field has the original value' do
  visit "#{STAFF_URL}/accessions/#{@accession_id}/edit"

  expect(find('#accession_accession_date_').value).to eq ORIGINAL_ACCESSION_DATE
end

When 'the Accession Identifier field has the original value' do
  visit "#{STAFF_URL}/accessions/#{@accession_id}/edit"

  expect(page).to have_field('Identifier', with: "Accession #{@uuid}")
end

Given 'the Accession is opened in edit mode by User A' do
  visit "#{STAFF_URL}/accessions"

  fill_in 'filter-text', with: @uuid

  within '.search-filter' do
    find('button').click
  end

  search_result_rows = all('#tabledSearchResults tbody tr')
  expect(search_result_rows.length).to eq 1

  within search_result_rows[0] do
    element = find('a', text: 'Edit')

    @accession_id = URI.decode_www_form_component(element[:href]).split('/').pop
  end

  click_on 'Edit'
end

Given 'the Accession is opened in edit mode by User B' do
  @user_b_session = Capybara::Session.new(:firefox_alternative_session)

  @user_b_session.visit(STAFF_URL)

  @user_b_session.fill_in 'username', with: 'test'
  @user_b_session.fill_in 'password', with: 'test'
  @user_b_session.click_on 'Sign In'
  expect(@user_b_session).to have_text 'Welcome to ArchivesSpace'

  @user_b_session.click_on 'Browse'
  @user_b_session.click_on 'Accessions'

  @user_b_session.fill_in 'filter-text', with: @uuid

  @user_b_session.find('.search-filter button').click

  @user_b_session.click_on 'Edit'
end

When 'User A clicks on {string}' do |string|
  click_on string
end

When 'User A changes the {string} field' do |field|
  fill_in field, with: SecureRandom.uuid, match: :first
end

Then 'a new Instance is added to the Accession with the following values' do |form_values_table|
  instances = all('#accession_instances_ .subrecord-form-list li.subrecord-form-wrapper')

  expect(instances.length).to eq @accession_number_of_instances + 1

  instance = instances.last

  form_values_hash = form_values_table.rows_hash
  form_values_hash.each do |field, value|
    if field == 'Top Container'
      expect(find('.top_container').text).to eq value
    else
      expect(instance.find_field(field, visible: true).value).to eq value.downcase.gsub(' ', '_')
    end
  end
end

CONFLICT_MESSAGE = '#form_messages .update-monitor-error'

After do
  @user_b_session&.driver&.quit
  @user_b_session = nil
end

Then 'User B sees a conflict message containing {string}' do |text|
  expect(@user_b_session).to have_css(CONFLICT_MESSAGE, text: text, wait: 30)
end

Then 'the conflict message cannot be dismissed' do
  expect(@user_b_session.find(CONFLICT_MESSAGE)).not_to have_css('.hide-alert', visible: :all)
end

Then 'the conflict message stays visible while User B scrolls' do
  @user_b_session.execute_script('window.scrollTo(0, document.documentElement.scrollHeight)')

  rect = @user_b_session.evaluate_script(<<~JS)
    (() => {
      const r = document.querySelector('#{CONFLICT_MESSAGE}').getBoundingClientRect();
      return { top: r.top, bottom: r.bottom, viewport: window.innerHeight };
    })()
  JS

  expect(rect['top']).to be >= 0
  expect(rect['bottom']).to be <= rect['viewport']
end

Then 'the conflict message is not replaced by later update checks' do
  @user_b_session.execute_script(<<~JS)
    document.querySelector('#{CONFLICT_MESSAGE}').dataset.e2eOriginal = 'true';
    const pollUrl = document.querySelector('[data-update-monitor-url]').dataset.updateMonitorUrl;
    $(document).ajaxComplete((event, xhr, settings) => {
      if (settings.url === pollUrl) document.body.dataset.e2ePolled = 'true';
    });
  JS

  expect(@user_b_session).to have_css('body[data-e2e-polled]', wait: 30)
  expect(@user_b_session).to have_css(CONFLICT_MESSAGE, count: 1)
  expect(@user_b_session).to have_css("#{CONFLICT_MESSAGE}[data-e2e-original]")
end

Then 'User B cannot save the Accession' do
  expect(@user_b_session).to have_css('.record-toolbar button[type=submit][disabled]')
end
