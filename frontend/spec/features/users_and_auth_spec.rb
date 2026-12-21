# frozen_string_literal: true

require 'spec_helper'
require 'rails_helper'

describe 'Users and Authentication', js: true do
  before(:each) do
    clear_cookies
  end

  shared_examples 'labeling form fields visibly' do |path, form_selector, fields|
    subject(:form) { find(form_selector) }

    before(:each) do
      visit path
    end

    it 'shows a visible label for each field, with no placeholders or aria-labels' do
      aggregate_failures do
        fields.each do |field|
          expect(form).to have_css("label[for=\"#{field[:id]}\"]", exact_text: field[:label])
          expect(form).to have_field(field[:label], id: field[:id], type: field[:type])
          expect(form).to have_css("##{field[:id]}[autocomplete=\"#{field[:autocomplete]}\"]")
        end

        expect(form).not_to have_css('input[aria-label]')
        expect(form).not_to have_css('input[placeholder]')
      end
    end
  end

  context 'on the login page' do
    it_behaves_like 'labeling form fields visibly', '/', 'form.login', [
      { label: 'Username', id: 'user_username', type: 'text', autocomplete: 'username' },
      { label: 'Password', id: 'user_password', type: 'password', autocomplete: 'current-password' }
    ]
  end

  context 'links in the login form text' do
    before(:each) do
      allow(AppConfig).to receive(:[]).and_call_original
      allow(AppConfig).to receive(:[]).with(:allow_user_registration).and_return(true)
      allow(AppConfig).to receive(:[]).with(:allow_password_reset).and_return(true)
      visit '/'
    end

    it 'underlines the Register now and Reset Password links' do
      within '#login-form-wrapper' do
        aggregate_failures do
          ['Register now', 'Reset Password'].each do |text|
            link = find_link(text)
            expect(link.evaluate_script('getComputedStyle(this).textDecorationLine'))
              .to eq('underline'), "expected the '#{text}' link to be underlined"
          end
        end
      end
    end

    it 'has no link-in-text-block or color-contrast violations' do
      expect(page).to be_axe_clean
        .within('#login-form-wrapper')
        .checking_only(:'link-in-text-block', :'color-contrast')
    end
  end

  context 'on the password reset page' do
    context 'when signed out' do
      it_behaves_like 'labeling form fields visibly', '/users/edit_password', '#login-form-wrapper form', [
        { label: 'Email Address', id: 'user_email', type: 'email', autocomplete: 'email' }
      ]
    end

    context 'when signed in' do
      before(:each) do
        login_admin
      end

      it_behaves_like 'labeling form fields visibly', '/users/edit_password', '#login-form-wrapper form', [
        { label: 'Password', id: 'user_password', type: 'password', autocomplete: 'new-password' },
        { label: 'Confirm Password', id: 'user_confirm_password', type: 'password', autocomplete: 'new-password' }
      ]
    end
  end

  it 'fails logins with invalid credentials' do
    now = Time.now.to_i

    visit '/'
    expect(page).to have_text 'Please Sign In'

    within "form.login" do
      fill_in "username", with: "username #{now}"
      fill_in "password", with: "password"

      click_button "Sign In"
    end

    expect(page).to have_text 'Login attempt failed'
  end

  it 'fails login when user is inactive' do
    user_inactive = create_user({}, false)

    visit '/'
    expect(page).to have_text 'Please Sign In'

    within "form.login" do
      fill_in "username", with: user_inactive.username
      fill_in "password", with: user_inactive.password

      click_button "Sign In"
    end

    expect(page).to have_text 'Login attempt failed'
  end

  it 'can register a new user and check that user has no repositories' do
    now = Time.now.to_i

    visit '/'
    expect(page).to have_text 'Please Sign In'

    click_on 'Register now'
    fill_in 'Username', with: "username #{now}"
    fill_in 'Full name', with: "Firstname Lastname #{now}"
    fill_in 'Password', with: 'password'
    fill_in 'Confirm password', with: 'password'

    # Click on create account
    element = find('button', text: 'Create Account', match: :first)
    element.click

    element = find('.user-label')
    expect(element).to have_text "username #{now}"

    # User has no repositories
    expect(page).to have_text 'You do not have access to any Repositories.'
    expect(page).to have_text 'Please contact your System Administrator to request access.'
    expect(page).not_to have_link('Select Repository')
  end

  it 'allows the admin user to become a different user' do
    user = create_user
    admin_user = BackendClientMethods::ASpaceUser.new('admin', 'admin')

    visit '/'
    expect(page).to have_text 'Please Sign In'

    within "form.login" do
      fill_in "username", with: admin_user.username
      fill_in "password", with: admin_user.password

      click_button "Sign In"
    end

    expect(page).to have_text 'Welcome to ArchivesSpace'
    element = find('.user-container')
    expect(element).to have_text 'admin'

    find('#user-menu-dropdown').click
    click_on 'Become User'
    fill_in 'select-user', with: user.username
    click_on 'Become User'

    expect(page).to have_text 'Successfully switched users'
  end

  it 'prevents any user from becoming the global admin' do
    admin_user = BackendClientMethods::ASpaceUser.new('admin', 'admin')

    visit '/'
    expect(page).to have_text 'Please Sign In'

    within "form.login" do
      fill_in "username", with: admin_user.username
      fill_in "password", with: admin_user.password

      click_button "Sign In"
    end

    expect(page).to have_text 'Welcome to ArchivesSpace'
    element = find('.user-container')
    expect(element).to have_text 'admin'

    find('#user-menu-dropdown').click
    click_on 'Become User'
    fill_in 'select-user', with: 'admin'
    click_on 'Become User'

    expect(page).to have_text 'Failed to switch to the specified user'
  end
end
