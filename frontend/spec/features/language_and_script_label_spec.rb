# frozen_string_literal: true

require 'spec_helper'
require 'rails_helper'

describe 'Language and script labels', js: true do
  before(:all) do
    @now = Time.now.to_i
    @repo = create(:repo, repo_code: "language_and_script_label_test_#{@now}")
    set_repo(@repo)

    @resource = create(:resource,
      title: "Language and Script Label Resource #{@now}",
      lang_materials: [{
        'jsonmodel_type' => 'lang_material',
        'language_and_script' => {'jsonmodel_type' => 'language_and_script', 'language' => 'eng', 'script' => 'Latn'}
      }]
    )
  end

  before(:each) do
    login_admin_and_select_repository(@repo)
  end

  context 'Language of Materials' do
    let(:show_path) { "/resources/#{@resource.id}" }
    let(:label) { '#resource_lang_materials_ .accordion-header-toggle__title' }

    it 'renders the language and script' do
      visit show_path
      expect(page).to have_css(label, exact_text: 'English (Latin script)')
    end

    context 'in another locale' do
      before { set_admin_locale_preference(:fr) }
      after { set_admin_locale_preference(:en) }

      it 'renders the language and script in the active locale' do
        visit_in_locale(show_path, :fr)
        expected = I18n.t('language_and_script._frontend.label_with_script',
          language: I18n.t('enumerations.language_iso639_2.eng', locale: :fr),
          script: I18n.t('enumerations.script_iso15924.Latn', locale: :fr),
          locale: :fr
        )
        expect(page).to have_css(label, exact_text: expected)
      end
    end
  end
end
