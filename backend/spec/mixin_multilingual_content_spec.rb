require 'spec_helper'

describe 'MultilingualContent mixin' do

  def eng_id
    enum_id = Enumeration.filter(:name => 'language_iso639_2').get(:id)
    EnumerationValue.filter(:enumeration_id => enum_id, :value => 'eng').get(:id)
  end

  def fre_id
    enum_id = Enumeration.filter(:name => 'language_iso639_2').get(:id)
    EnumerationValue.filter(:enumeration_id => enum_id, :value => 'fre').get(:id)
  end

  def latn_id
    enum_id = Enumeration.filter(:name => 'script_iso15924').get(:id)
    EnumerationValue.filter(:enumeration_id => enum_id, :value => 'Latn').get(:id)
  end

  def default_lang_id
    enum_id = Enumeration.filter(:name => 'language_iso639_2').get(:id)
    EnumerationValue.filter(:enumeration_id => enum_id, :value => AppConfig[:mlc_default_language]).get(:id)
  end

  def default_script_id
    enum_id = Enumeration.filter(:name => 'script_iso15924').get(:id)
    EnumerationValue.filter(:enumeration_id => enum_id, :value => AppConfig[:mlc_default_script]).get(:id)
  end

  def resource_mlc
    Resource.db[:resource_mlc]
  end

  def create_resource_with_primary_lang
    create_resource(
      :lang_descriptions => [{
        "language"   => "eng",
        "script"     => "Latn",
        "is_primary" => true
      }]
    )
  end

  def with_language_context(language_id:, script_id:)
    orig = RequestContext.get(:language_of_description)
    RequestContext.put(:language_of_description, { language_id: language_id, script_id: script_id })
    yield
  ensure
    RequestContext.put(:language_of_description, orig)
  end

  def without_language_context
    orig = RequestContext.get(:language_of_description)
    RequestContext.put(:language_of_description, nil)
    yield
  ensure
    RequestContext.put(:language_of_description, orig)
  end

  describe '.set_multilingual_fields' do
    it 'records declared field names on the class' do
      expect(Resource.get_multilingual_fields).to include(:title)
      expect(Resource.get_multilingual_fields).to include(:finding_aid_title)
    end

    it 'defines getter and setter instance methods for each field' do
      expect(Resource.instance_methods).to include(:title)
      expect(Resource.instance_methods).to include(:title=)
      expect(Resource.instance_methods).to include(:finding_aid_note)
      expect(Resource.instance_methods).to include(:finding_aid_note=)
    end
  end

  describe '.mlc_table' do
    it 'returns the correct _mlc table name for each model' do
      expect(Resource.mlc_table).to eq(:resource_mlc)
      expect(Accession.mlc_table).to eq(:accession_mlc)
      expect(ArchivalObject.mlc_table).to eq(:archival_object_mlc)
      expect(DigitalObject.mlc_table).to eq(:digital_object_mlc)
      expect(DigitalObjectComponent.mlc_table).to eq(:digital_object_component_mlc)
    end
  end

  describe '#get_field_value' do
    context 'when no language context is set' do
      it 'returns the primary language value when it matches the AppConfig default' do
        resource = create_resource_with_primary_lang
        resource_mlc.where(:resource_id => resource.id).delete
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => eng_id,
          :script_id   => latn_id,
          :title       => "Primary language title"
        )

        without_language_context do
          expect(Resource[resource.id].get_field_value(:title)).to eq("Primary language title")
        end
      end

      it 'returns the primary language value rather than the AppConfig default language value, when they differ' do
        resource = create_resource(
          :lang_descriptions => [{"language" => "fre", "script" => "Latn", "is_primary" => true}]
        )
        resource_mlc.where(:resource_id => resource.id).delete
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => fre_id,
          :script_id   => latn_id,
          :title       => "Titre principal"
        )
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => eng_id,
          :script_id   => latn_id,
          :title       => "AppConfig default language title"
        )

        without_language_context do
          expect(Resource[resource.id].get_field_value(:title)).to eq("Titre principal")
        end
      end

      it 'returns the AppConfig default language value as a last resort when the record has no primary language' do
        resource = create_resource(:lang_descriptions => [])
        resource_mlc.where(:resource_id => resource.id).delete
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => default_lang_id,
          :script_id   => default_script_id,
          :title       => "Default language title"
        )

        without_language_context do
          expect(Resource[resource.id].get_field_value(:title)).to eq("Default language title")
        end
      end
    end

    context 'when a language context is set' do
      it 'returns the value for that language' do
        resource = create_resource_with_primary_lang
        resource_mlc.where(:resource_id => resource.id).delete
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => eng_id,
          :script_id   => latn_id,
          :title       => "English title"
        )
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => fre_id,
          :script_id   => latn_id,
          :title       => "Titre français"
        )

        with_language_context(language_id: fre_id, script_id: latn_id) do
          expect(Resource[resource.id].get_field_value(:title)).to eq("Titre français")
        end
      end

      it 'returns nil so the field renders blank when no row exists for the requested non-primary language, even though a primary language row exists' do
        resource = create_resource_with_primary_lang
        resource_mlc.where(:resource_id => resource.id).delete
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => eng_id,
          :script_id   => latn_id,
          :title       => "English title"
        )

        with_language_context(language_id: fre_id, script_id: latn_id) do
          expect(Resource[resource.id].get_field_value(:title)).to be_nil
        end
      end

      it 'returns nil so the field renders blank when the requested non-primary language row has a nil value' do
        resource = create_resource_with_primary_lang
        resource_mlc.where(:resource_id => resource.id).delete
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => eng_id,
          :script_id   => latn_id,
          :title       => "English title"
        )
        # French row exists but title has not been filled in yet
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => fre_id,
          :script_id   => latn_id,
          :title       => nil
        )

        with_language_context(language_id: fre_id, script_id: latn_id) do
          expect(Resource[resource.id].get_field_value(:title)).to be_nil
        end
      end

      it 'falls back to the AppConfig default language value when the requested language is explicitly the primary language and its row has no value' do
        resource = create_resource(
          :lang_descriptions => [{"language" => "fre", "script" => "Latn", "is_primary" => true}]
        )
        resource_mlc.where(:resource_id => resource.id).delete
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => fre_id,
          :script_id   => latn_id,
          :title       => nil
        )
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => default_lang_id,
          :script_id   => default_script_id,
          :title       => "Default language title"
        )

        with_language_context(language_id: fre_id, script_id: latn_id) do
          expect(Resource[resource.id].get_field_value(:title)).to eq("Default language title")
        end
      end
    end
  end

  describe 'RequestContext.requested_description_language' do
    context 'when no language has been explicitly set on the request context' do
      it 'returns nil' do
        without_language_context do
          expect(RequestContext.requested_description_language).to be_nil
        end
      end

      it 'still returns nil after description_language has been called' do
        without_language_context do
          RequestContext.description_language
          expect(RequestContext.requested_description_language).to be_nil
        end
      end
    end

    context 'when a language has been explicitly set' do
      it 'returns that language' do
        with_language_context(language_id: fre_id, script_id: latn_id) do
          result = RequestContext.requested_description_language
          expect(result[:language_id]).to eq(fre_id)
          expect(result[:script_id]).to eq(latn_id)
        end
      end
    end
  end

  describe '#set_field_value' do
    context 'when no mlc row exists' do
      it 'inserts a new row' do
        resource = create_resource_with_primary_lang
        resource_mlc.where(:resource_id => resource.id).delete

        resource.set_field_value(:title, "Inserted title")

        row = resource_mlc.where(:resource_id => resource.id).first
        expect(row).not_to be_nil
        expect(row[:title]).to eq("Inserted title")
      end
    end

    context 'when an mlc row already exists' do
      it 'updates the existing row rather than inserting a duplicate' do
        resource = create_resource_with_primary_lang
        resource_mlc.where(:resource_id => resource.id).delete
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => eng_id,
          :script_id   => latn_id,
          :title       => "Original title"
        )

        resource.set_field_value(:title, "Updated title")

        rows = resource_mlc.where(:resource_id => resource.id).all
        expect(rows.length).to eq(1)
        expect(rows.first[:title]).to eq("Updated title")
      end
    end

    context 'when a language context is set' do
      it "writes to that language's row without affecting other languages" do
        resource = create_resource_with_primary_lang
        resource_mlc.where(:resource_id => resource.id).delete
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => eng_id,
          :script_id   => latn_id,
          :title       => "English title"
        )

        with_language_context(language_id: fre_id, script_id: latn_id) do
          resource.set_field_value(:title, "Titre français")
        end

        expect(resource_mlc.where(:resource_id => resource.id, :language_id => fre_id).first[:title]).to eq("Titre français")
        expect(resource_mlc.where(:resource_id => resource.id, :language_id => eng_id).first[:title]).to eq("English title")
      end
    end

    context 'when no language context or primary language is set' do
      it 'falls back to the AppConfig default language' do
        resource = create_resource(:lang_descriptions => [])

        without_language_context do
          resource.set_field_value(:title, "Default language title")
        end

        row = resource_mlc.where(
          :resource_id => resource.id,
          :language_id => default_lang_id,
          :script_id   => default_script_id
        ).first
        expect(row).not_to be_nil
        expect(row[:title]).to eq("Default language title")
      end
    end

    context 'when no language context is set on an existing record with a non-default primary language' do
      it 'writes to the primary language row rather than the AppConfig default' do
        resource = create_resource(
          :lang_descriptions => [{
            "language"   => "fre",
            "script"     => "Latn",
            "is_primary" => true
          }]
        )
        resource_mlc.where(:resource_id => resource.id).delete
        resource_mlc.insert(
          :resource_id => resource.id,
          :language_id => fre_id,
          :script_id   => latn_id,
          :title       => "Titre original"
        )

        without_language_context do
          resource.set_field_value(:title, "Titre modifié")
        end

        expect(resource_mlc.where(:resource_id => resource.id, :language_id => fre_id).first[:title])
          .to eq("Titre modifié")
        expect(resource_mlc.where(:resource_id => resource.id, :language_id => eng_id).first).to be_nil
      end
    end
  end

  describe 'the first save of a new record' do
    shared_examples 'a record saved under its own primary language' do |factory_method, model|
      def mlc_rows_for(model, record)
        model.db[model.mlc_table].where(:"#{model.table_name}_id" => record.id)
      end

      let(:record_with_french_primary) do
        without_language_context do
          send(factory_method,
               :title => "Titre principal",
               :lang_descriptions => [{
                 "language"   => "fre",
                 "script"     => "Latn",
                 "is_primary" => true
               }])
        end
      end

      context 'when the record declares a primary language other than the AppConfig default' do
        it 'writes the initial field values to the primary language row' do
          row = mlc_rows_for(model, record_with_french_primary)
                  .where(:language_id => fre_id, :script_id => latn_id).first

          expect(row).not_to be_nil
          expect(row[:title]).to eq("Titre principal")
        end

        it 'does not write the initial field values to the AppConfig default language row' do
          row = mlc_rows_for(model, record_with_french_primary)
                  .where(:language_id => default_lang_id, :script_id => default_script_id).first

          expect(row).to be_nil
        end

        it 'reads the value back from the primary language' do
          record = record_with_french_primary

          without_language_context do
            expect(record.get_field_value(:title)).to eq("Titre principal")
          end
        end
      end

      context 'when the record declares no primary language' do
        it 'still falls back to the AppConfig default language row' do
          record = without_language_context do
            send(factory_method, :title => "Untranslated title", :lang_descriptions => [])
          end

          row = mlc_rows_for(model, record)
                  .where(:language_id => default_lang_id, :script_id => default_script_id).first

          expect(row).not_to be_nil
          expect(row[:title]).to eq("Untranslated title")
        end
      end
    end

    describe 'a resource' do
      it_behaves_like 'a record saved under its own primary language', :create_resource, Resource
    end

    describe 'an accession' do
      it_behaves_like 'a record saved under its own primary language', :create_accession, Accession
    end

    describe 'a digital object' do
      it_behaves_like 'a record saved under its own primary language', :create_digital_object, DigitalObject
    end
  end

  describe '.mlc_primary_language_by_id' do
    it 'returns the primary language of description of each record' do
      resource = create_resource_with_primary_lang

      expect(Resource.mlc_primary_language_by_id([resource.id])).to eq(resource.id => {language_id: eng_id, script_id: latn_id})
    end

    it 'returns nothing for a model without languages of description' do
      expect(ArchivalObject.mlc_primary_language_by_id([1])).to eq({})
    end
  end

  describe '.mlc_field_values' do
    let(:resource) { create_resource_with_primary_lang }
    let(:primary_language_by_id) { Resource.mlc_primary_language_by_id([resource.id]) }

    before do
      resource_mlc.where(:resource_id => resource.id).update(:title => 'English title')
      resource_mlc.insert(:resource_id => resource.id, :language_id => fre_id, :script_id => latn_id, :title => 'French title')
    end

    it 'returns the value in the primary language without a language context' do
      without_language_context do
        expect(Resource.mlc_field_values([resource.id], :title, primary_language_by_id)).to eq(resource.id => 'English title')
      end
    end

    it 'returns the value in the requested language' do
      with_language_context(language_id: fre_id, script_id: latn_id) do
        expect(Resource.mlc_field_values([resource.id], :title, primary_language_by_id)).to eq(resource.id => 'French title')
      end
    end

    it 'falls back to the primary language when the requested language has no value' do
      resource_mlc.where(:resource_id => resource.id, :language_id => fre_id).update(:title => nil)

      with_language_context(language_id: fre_id, script_id: latn_id) do
        expect(Resource.mlc_field_values([resource.id], :title, primary_language_by_id)).to eq(resource.id => 'English title')
      end
    end

    it 'falls back to the AppConfig default language without a primary language' do
      without_language_context do
        expect(Resource.mlc_field_values([resource.id], :title, {})[resource.id]).to eq(
          resource_mlc.where(:resource_id => resource.id, :language_id => default_lang_id, :script_id => default_script_id).get(:title)
        )
      end
    end

    it 'omits records without a value in any language of the lookup' do
      resource_mlc.where(:resource_id => resource.id).update(:title => nil)

      expect(Resource.mlc_field_values([resource.id], :title, primary_language_by_id)).to eq({})
    end
  end

end
