require_relative 'converter'
require_relative '../lib/event_builder'

class AccessionConverter < Converter

  require_relative 'lib/csv_converter'
  include ASpaceImport::CSVConvert

  SUPPORTED_AGENT_TYPES = %w[agent_person agent_family agent_corporate_entity].freeze

  repeatable_record :extent
  repeatable_record :external_document
  repeatable_record :agent, :fields => %w[
    record_id
    role
    relator
    type
    contact_1_address_1
    contact_1_address_2
    contact_1_address_3
    contact_1_city
    contact_1_country
    contact_1_email
    contact_1_fax_1_number
    contact_1_name
    contact_1_post_code
    contact_1_region
    contact_1_salutation
    contact_1_telephone_1_number
    contact_1_telephone_1_ext
    name_1_authority_id
    name_1_dates
    name_1_fuller_form
    name_1_name_order
    name_1_number
    name_1_prefix
    name_1_title
    name_1_primary_name
    name_1_qualifier
    name_1_rest_of_name
    name_1_rules
    name_1_sort_name
    name_1_source
    name_1_subordinate_name_1
    name_1_subordinate_name_2
    name_1_suffix
    note_1_content_1
    note_1_citation_1
  ], :parse => false
  repeatable_record :subject, :fields => %w[record_id source term_1_term term_1_type], :parse => false
  repeatable_record :instance, :fields => %w[
    type
    top_container_uri
    top_container_type
    top_container_indicator
    top_container_barcode
    top_container_container_profile_uri
    type_2
    indicator_2
    barcode_2
    type_3
    indicator_3
  ], :parse => false
  repeatable_record :event, :fields => %w[type date_expression outcome_note], :parse => false

  TOP_CONTAINER_CREATION_FIELDS = %w[
    top_container_type
    top_container_indicator
    top_container_barcode
    top_container_container_profile_uri
  ].freeze

  def self.import_types(show_hidden = false)
    [
     {
       :name => "accession_csv",
       :description => "Import Accession records from a CSV file"
     }
    ]
  end

  def self.instance_for(type, input_file)
    if type == "accession_csv"
      self.new(input_file)
    else
      nil
    end
  end


  def self.repeatable_record_header(header)
    return nil if header.match?(/\Aextent_\d+_extent_type\z/)

    super(header.sub(/\A(extent_\d+)_type\z/, '\1_extent_type'))
  end


  def self.configure
    {
      # 1. Map directly parsed cell data to RecordProxy property paths
      # {column header} => {data address}
      # or,
      # {column header} => [{filter method}, {data address}]
      #
      # Composite repeatable groups declared with :parse => false are assembled in
      # after_row_parsed.

      'accession_title' => 'accession.title',
      'accession_id_1' => 'accession.id_0',
      'accession_id_2' => 'accession.id_1',
      'accession_id_3' => 'accession.id_2',
      'accession_id_4' => 'accession.id_3',
      'accession_date' => [date_flip, 'accession.accession_date'],
      'accession_access_restrictions' => 'accession.access_restrictions',
      'accession_access_restrictions_note' => 'accession.access_restrictions_note',
      'accession_acquisition_type' => 'accession.acquisition_type',
      'accession_condition_description' => 'accession.condition_description',
      'accession_content_description' => 'accession.content_description',
      'accession_disposition' => 'accession.disposition',
      'accession_general_note' => 'accession.general_note',
      'accession_inventory' => 'accession.inventory',
      'accession_provenance' => 'accession.provenance',
      'accession_publish' => [normalize_boolean, 'accession.publish'],
      'accession_resource_type' => 'accession.resource_type',
      'accession_language' => 'accession.language',
      'accession_script' => 'accession.script',
      'accession_restrictions_apply' => 'accession.restrictions_apply',
      'accession_retention_rule' => 'accession.retention_rule',
      'accession_use_restrictions' => 'accession.use_restrictions',
      'accession_use_restrictions_note' => 'accession.use_restrictions_note',

      'collection_management_processing_hours_total' => 'collection_management.processing_hours_total',
      'collection_management_processing_plan' => 'collection_management.processing_plan',
      'collection_management_processing_priority' => 'collection_management.processing_priority',
      'collection_management_processing_total_extent' => 'collection_management.processing_total_extent',
      'collection_management_processing_total_extent_type' => 'collection_management.processing_total_extent_type',
      'collection_management_processing_status' => 'collection_management.processing_status',
      'collection_management_processors' => 'collection_management.processors',
      'collection_management_rights_determined' => 'collection_management.rights_determined',

      'lang_material_1_language_and_script_language' => 'lang_material.language',
      'lang_material_1_language_and_script_script' => 'lang_material.script',

      'date_1_label' => 'date_1.label',
      'date_1_expression' => 'date_1.expression',
      'date_1_begin' => 'date_1.begin',
      'date_1_end' => 'date_1.end',
      'date_1_type' => 'date_1.date_type',

      'date_2_label' => 'date_2.label',
      'date_2_expression' => 'date_2.expression',
      'date_2_begin' => 'date_2.begin',
      'date_2_end' => 'date_2.end',
      'date_2_type' => 'date_2.date_type',

      'user_defined_boolean_1' => [normalize_boolean, 'user_defined.boolean_1'],
      'user_defined_boolean_2' => [normalize_boolean, 'user_defined.boolean_2'],
      'user_defined_boolean_3' => [normalize_boolean, 'user_defined.boolean_3'],
      'user_defined_integer_1' => 'user_defined.integer_1',
      'user_defined_integer_2' => 'user_defined.integer_2',
      'user_defined_integer_3' => 'user_defined.integer_3',
      'user_defined_real_1' => 'user_defined.real_1',
      'user_defined_real_2' => 'user_defined.real_2',
      'user_defined_real_3' => 'user_defined.real_3',
      'user_defined_string_1' => 'user_defined.string_1',
      'user_defined_string_2' => 'user_defined.string_2',
      'user_defined_string_3' => 'user_defined.string_3',
      'user_defined_string_4' => 'user_defined.string_4',
      'user_defined_text_1' => 'user_defined.text_1',
      'user_defined_text_2' => 'user_defined.text_2',
      'user_defined_text_3' => 'user_defined.text_3',
      'user_defined_text_4' => 'user_defined.text_4',
      'user_defined_text_5' => 'user_defined.text_5',
      'user_defined_date_1' => 'user_defined.date_1',
      'user_defined_date_2' => 'user_defined.date_2',
      'user_defined_date_3' => 'user_defined.date_3',
      'user_defined_enum_1' => 'user_defined.enum_1',
      'user_defined_enum_2' => 'user_defined.enum_2',
      'user_defined_enum_3' => 'user_defined.enum_3',
      'user_defined_enum_4' => 'user_defined.enum_4',

      # 2. Define RecordProxy lifecycle handlers for directly parsed records
      #    :record_type - schema type, if different from the handler key
      #    :defaults - properties to set when no value appears in the source data
      #    :on_row_complete - Proc run after the CSV row has been parsed
      #        param 1 is the set of objects generated by the row
      #        param 2 is the object represented by this handler

      :lang_material => {
        :on_create => Proc.new {|data, obj|
          obj.language_and_script = {'jsonmodel_type' => 'language_and_script', 'language' => data['language'], 'script' => data['script']}
        },
        :on_row_complete => Proc.new {|cache, this|
          accession = cache.find {|obj| obj.class.record_type =~ /^accession/ }
          accession.lang_materials << this
        }
      },

      :date_1 => {
        :record_type => :date,
        :defaults => date_defaults,
        :on_row_complete => Proc.new { |queue, date|
          queue.select {|obj| obj.class.record_type == 'accession'}.each do |accession|
            verify_date_type(date)

            accession.dates << date
          end
        }


      },

      :date_2 => {
        :record_type => :date,
        :defaults => date_defaults,
        :on_row_complete => Proc.new { |queue, date|
          queue.select {|obj| obj.class.record_type == 'accession'}.each do |accession|
            verify_date_type(date)

            accession.dates << date
          end
        }
      },

      :extent => {
        :on_row_complete => Proc.new { |queue, extent|
          queue.select {|obj| obj.class.record_type == 'accession'}.each do |accession|
            accession.extents << extent
          end
        }
      },

      :external_document => {
        :on_row_complete => Proc.new { |queue, document|
          queue.select {|obj| obj.class.record_type == 'accession'}.each do |accession|
            accession.external_documents << document
          end
        }
      },

      :collection_management => {
        :on_row_complete => Proc.new { |queue, cm|
          queue.select {|obj| obj.class.record_type == 'accession'}.each do |accession|
            accession.collection_management = cm
          end
        }
      },

      :user_defined => {
        :on_row_complete => Proc.new { |queue, user_defined|
          queue.select {|obj| obj.class.record_type == 'accession'}.each do |accession|
            accession.user_defined = user_defined
          end
        }
      },

    }
  end


  private

  def after_row_parsed(row)
    accession = @batch.working_area.find {|obj| obj.class.record_type == 'accession' }
    if accession
      append_agents(repeatable_row_data('agent', row), accession)
      append_subjects(repeatable_row_data('subject', row), accession)
      append_instances(repeatable_row_data('instance', row), accession)
      append_events(repeatable_row_data('event', row), accession)
    end
  end


  def append_agents(agent_groups, accession)
    agent_groups.each do |index, values|
      values = normalize_agent_values(values)
      next if values.values.all? {|value| blank_value?(value) }

      create_values = values.reject {|property, _value| %w[record_id role relator type].include?(property) }.values
      record_id = values['record_id'] unless blank_value?(values['record_id'])
      if record_id && create_values.any? {|value| !blank_value?(value) }
        raise AccessionConverterAgentModeConflictError,
              I18n.t('importer.error.agent_mode_conflict', :index => index)
      end

      if record_id
        accession.linked_agents << agent_relationship(values, agent_uri(index, values['type'], record_id))
      else
        agent = build_agent(index, values)
        accession.linked_agents << agent_relationship(values, agent.uri)
        @batch << agent
      end
    end
  end


  def normalize_agent_values(values)
    values.to_h do |property, value|
      normalized = blank_value?(value) || value == 'NULL' ? nil : value
      normalized = normalize_record_id(normalized) if property == 'record_id'

      [property, normalized]
    end
  end


  def agent_uri(index, agent_type, record_id)
    uri_type = agent_type_from_uri(record_id)

    if uri_type.nil?
      if record_uri?(record_id)
        raise AccessionConverterInvalidRecordIdError,
              I18n.t('importer.error.unrecognized_record_uri',
                     :index => index, :record_id => record_id)
      end

      verify_agent_type(index, agent_type, record_id)

      return resolve_record_uri(index, agent_type.to_sym, record_id)
    end

    unless blank_value?(agent_type)
      verify_agent_type(index, agent_type, record_id)

      unless agent_type == uri_type
        raise AccessionConverterInvalidAgentTypeError,
              I18n.t('importer.error.agent_type_uri_mismatch',
                     :index => index, :agent_type => agent_type, :record_id => record_id)
      end
    end

    resolve_record_uri(index, uri_type.to_sym, record_id)
  end


  def record_uri?(value)
    value.to_s.strip.start_with?('/')
  end


  def agent_type_from_uri(record_id)
    return nil unless record_uri?(record_id)

    value = record_id.to_s.strip
    SUPPORTED_AGENT_TYPES.find do |type|
      JSONModel(type.to_sym).id_for(value, {}, true)
    end
  end


  def resolve_record_uri(index, record_type, record_id)
    ASpaceImport::Utils.record_uri(record_type, record_id)
  rescue ASpaceImport::Utils::InvalidRecordReference => e
    key = e.reason == :unrecognized_uri ? 'importer.error.unrecognized_record_uri' : 'importer.error.invalid_record_id'

    raise AccessionConverterInvalidRecordIdError,
          I18n.t(key, :index => index, :record_id => e.value)
  end


  def verify_agent_type(index, agent_type, record_id = nil)
    return if SUPPORTED_AGENT_TYPES.include?(agent_type)

    key = if blank_value?(agent_type)
            record_id ? 'importer.error.missing_agent_type_for_link' : 'importer.error.missing_agent_type'
          else
            record_id ? 'importer.error.invalid_agent_type_for_link' : 'importer.error.invalid_agent_type'
          end

    raise AccessionConverterInvalidAgentTypeError,
          I18n.t(key,
                 :index => index,
                 :agent_type => agent_type,
                 :record_id => record_id,
                 :allowed => SUPPORTED_AGENT_TYPES)
  end


  def agent_relationship(values, uri)
    relationship = {'ref' => uri}
    relationship['role'] = values['role'] unless blank_value?(values['role'])
    relationship['relator'] = values['relator'] unless blank_value?(values['relator'])
    relationship
  end


  def build_agent(index, values)
    agent_type = values['type']
    verify_agent_type(index, agent_type)

    attributes = agent_creation_attributes(values)
    agent = ASpaceImport::JSONModel(agent_type.to_sym).new
    agent.names = [build_agent_name(agent_type, attributes[:name])]

    contact = build_agent_contact(attributes[:contact], attributes[:telephone], attributes[:fax])
    agent.agent_contacts = [contact] if contact

    note = build_agent_note(attributes[:note])
    agent.notes = [note] if note

    agent
  end


  def build_agent_name(agent_type, values)
    name_type = agent_type.sub(/agent_/, 'name_').to_sym
    name = ASpaceImport::JSONModel(name_type).new
    assign_agent_properties(name, name_type, values)

    if agent_type == 'agent_family' && !blank_value?(values['primary_name'])
      name.family_name = normalize_schema_value(:name_family, 'family_name', values['primary_name'])
    end
    name.sort_name_auto_generate = false unless blank_value?(values['sort_name'])

    name
  end


  def build_agent_contact(contact_values, telephone_values, fax_values)
    values = contact_values.values + telephone_values.values + fax_values.values
    return nil if values.all? {|value| blank_value?(value) }

    contact = ASpaceImport::JSONModel(:agent_contact).new
    assign_agent_properties(contact, :agent_contact, contact_values)
    contact.telephones = [
      build_agent_telephone('fax', fax_values),
      build_agent_telephone('home', telephone_values),
    ].compact

    contact
  end


  def build_agent_telephone(number_type, values)
    return nil if blank_value?(values['number'])

    telephone = {
      'jsonmodel_type' => 'telephone',
      'number_type' => number_type,
      'number' => normalize_schema_value(:telephone, 'number', values['number']),
    }
    unless blank_value?(values['ext'])
      telephone['ext'] = normalize_schema_value(:telephone, 'ext', values['ext'])
    end

    telephone
  end


  def build_agent_note(values)
    content = values['content']
    citation = values['citation']
    return nil if blank_value?(content) && blank_value?(citation)

    subnotes = []
    unless blank_value?(content)
      subnotes << {
        'jsonmodel_type' => 'note_text',
        'content' => normalize_schema_value(:note_text, 'content', content),
      }
    end
    unless blank_value?(citation)
      subnotes << {
        'jsonmodel_type' => 'note_citation',
        'content' => [normalize_schema_value(:note_citation, 'content', citation)],
      }
    end

    ASpaceImport::JSONModel(:note_bioghist).new('subnotes' => subnotes)
  end


  def assign_agent_properties(record, record_type, values)
    schema_properties = record.class.schema['properties']
    values.each do |property, value|
      next if blank_value?(value)
      next unless schema_properties.has_key?(property)

      record.send("#{property}=", normalize_schema_value(record_type, property, value))
    end
  end


  def agent_creation_attributes(values)
    contact = agent_group_values(values, 'contact_1_')
    telephone = {
      'number' => contact.delete('telephone_1_number'),
      'ext' => contact.delete('telephone_1_ext'),
    }
    fax = {'number' => contact.delete('fax_1_number')}

    {
      :name => agent_group_values(values, 'name_1_'),
      :contact => contact,
      :telephone => telephone,
      :fax => fax,
      :note => {
        'content' => values['note_1_content_1'],
        'citation' => values['note_1_citation_1'],
      },
    }
  end


  def agent_group_values(values, prefix)
    values.each_with_object({}) do |(property, value), result|
      next unless property.start_with?(prefix)

      result[property.delete_prefix(prefix)] = value
    end
  end


  def normalize_record_id(value)
    return nil if blank_value?(value) || value == 'NULL'

    value.strip
  end


  def blank_value?(value)
    value.nil? || value.to_s.strip.empty?
  end


  def append_subjects(subject_groups, accession)
    subject_groups.each do |index, values|
      values = normalize_subject_values(values)
      next if values.values.all? {|value| blank_value?(value) }

      create_values = values.reject {|property, _value| property == 'record_id' }.values
      record_id = values['record_id'] unless blank_value?(values['record_id'])
      if record_id && create_values.any? {|value| !blank_value?(value) }
        raise AccessionConverterSubjectModeConflictError,
              I18n.t('importer.error.subject_mode_conflict', :index => index)
      end

      if record_id
        accession.subjects << {'ref' => resolve_record_uri(index, :subject, record_id)}
      else
        subject = ASpaceImport::JSONModel(:subject).new
        subject.source = values['source'] unless blank_value?(values['source'])
        subject.terms = [{
          :term => values['term_1_term'],
          :term_type => values['term_1_type'],
          :vocabulary => '/vocabularies/1',
        }]
        subject.vocabulary = '/vocabularies/1'

        accession.subjects << {'ref' => subject.uri}
        @batch << subject
      end
    end
  end


  def normalize_subject_values(values)
    {
      'record_id' => normalize_record_id(values['record_id']),
      'source' => normalize_schema_value(:subject, 'source', values['source']),
      'term_1_term' => normalize_schema_value(:term, 'term', values['term_1_term']),
      'term_1_type' => normalize_schema_value(:term, 'term_type', values['term_1_type']),
    }
  end


  def append_instances(instance_groups, accession)
    instance_groups.each do |index, values|
      values = normalize_instance_values(values)
      next if values.values.all? {|value| blank_value?(value) }

      top_container_uri = values['top_container_uri']
      top_container_creation_values = values.values_at(*TOP_CONTAINER_CREATION_FIELDS)
      if top_container_uri && top_container_creation_values.any?
        raise AccessionConverterTopContainerModeConflictError,
              I18n.t('importer.error.top_container_mode_conflict', :index => index)
      end

      container_profile_uri = values['top_container_container_profile_uri']
      if container_profile_uri && !container_profile_uri.match?(%r{\A/container_profiles/\d+\z})
        raise AccessionConverterInvalidContainerProfileURIError,
              I18n.t('importer.error.invalid_container_profile_uri',
                     :index => index, :container_profile_uri => container_profile_uri)
      end

      if top_container_uri
        unless top_container_uri.match?(%r{\A/repositories/\d+/top_containers/\d+\z})
          raise AccessionConverterInvalidTopContainerURIError,
                I18n.t('importer.error.invalid_top_container_uri',
                       :index => index, :top_container_uri => top_container_uri)
        end
      else
        top_container_uri = find_or_create_top_container_uri(values, index)
      end

      sub_container = ASpaceImport::JSONModel(:sub_container).new
      sub_container.top_container = {'ref' => top_container_uri}
      sub_container.type_2 = values['type_2']
      sub_container.indicator_2 = values['indicator_2']
      sub_container.barcode_2 = values['barcode_2']
      sub_container.type_3 = values['type_3']
      sub_container.indicator_3 = values['indicator_3']

      instance = ASpaceImport::JSONModel(:instance).new
      instance.instance_type = values['type']
      instance.sub_container = sub_container
      accession.instances << instance
    end
  end


  def find_or_create_top_container_uri(values, index)
    barcode = values['top_container_barcode']
    creating = top_container_creation_values?(values)

    unless blank_value?(barcode)
      existing_uri = top_container_uri_by_barcode[barcode] || TopContainer.for_barcode(barcode)&.uri

      if existing_uri
        if creating
          raise AccessionConverterDuplicateTopContainerBarcodeError,
                I18n.t('importer.error.duplicate_top_container_barcode',
                       :index => index, :barcode => barcode, :top_container_uri => existing_uri)
        end

        top_container_uri_by_barcode[barcode] = existing_uri
        return existing_uri
      end

      unless creating
        raise AccessionConverterUnknownTopContainerBarcodeError,
              I18n.t('importer.error.unknown_top_container_barcode',
                     :index => index, :barcode => barcode)
      end
    end

    top_container = ASpaceImport::JSONModel(:top_container).new
    top_container.type = values['top_container_type']
    top_container.indicator = values['top_container_indicator']
    top_container.barcode = barcode
    if values['top_container_container_profile_uri']
      top_container.container_profile = {
        'ref' => values['top_container_container_profile_uri'],
      }
    end

    @batch << top_container
    top_container_uri_by_barcode[barcode] = top_container.uri if barcode
    top_container.uri
  end


  def top_container_uri_by_barcode
    @top_container_uri_by_barcode ||= {}
  end


  def top_container_creation_values?(values)
    (TOP_CONTAINER_CREATION_FIELDS - %w[top_container_barcode]).any? do |field|
      !blank_value?(values[field])
    end
  end


  def normalize_instance_values(values)
    {
      'type' => normalize_schema_value(:instance, 'instance_type', values['type']),
      'top_container_uri' => normalize_schema_value(:top_container, 'uri', values['top_container_uri']),
      'top_container_type' => normalize_schema_value(:top_container, 'type', values['top_container_type']),
      'top_container_indicator' => normalize_schema_value(:top_container, 'indicator', values['top_container_indicator']),
      'top_container_barcode' => normalize_schema_value(:top_container, 'barcode', values['top_container_barcode']),
      'top_container_container_profile_uri' => normalize_schema_value(:container_profile, 'uri', values['top_container_container_profile_uri']),
      'type_2' => normalize_schema_value(:sub_container, 'type_2', values['type_2']),
      'indicator_2' => normalize_schema_value(:sub_container, 'indicator_2', values['indicator_2']),
      'barcode_2' => normalize_schema_value(:sub_container, 'barcode_2', values['barcode_2']),
      'type_3' => normalize_schema_value(:sub_container, 'type_3', values['type_3']),
      'indicator_3' => normalize_schema_value(:sub_container, 'indicator_3', values['indicator_3']),
    }
  end


  def append_events(event_groups, accession)
    event_groups.each do |index, values|
      values = values.transform_values {|value| blank_value?(value) || value == 'NULL' ? nil : value.strip }
      next if values.values.none?

      builder = EventBuilder.new(
        :attributes => {
          :event_type => values['type'],
          :date_expression => self.class.date_flip.call(values['date_expression'] || 'unknown'),
          :outcome_note => values['outcome_note'],
        },
        :controlled_value_resolver => method(:controlled_value)
      )
      unless builder.errors.empty?
        raise AccessionConverterEventError,
              builder.errors.map {|error| event_error_message(index, error) }.join("\n")
      end

      @batch << ASpaceImport::JSONModel(:event).new(
        builder.to_h(
          :source_uri => accession.uri,
          :system_agent_ref => '/agents/software/1',
          :date_type => 'inclusive'
        )
      )
    end
  end


  def event_error_message(index, error)
    key = error[:code] == :required ? 'event_required_field' : 'event_invalid_controlled_value'

    I18n.t("importer.error.#{key}",
           :index => index,
           :field => "event_#{index}_#{error[:attribute].to_s.delete_prefix('event_')}",
           :value => error[:value])
  end


  def controlled_value(list_name, value)
    @controlled_value_lists ||= {}
    @controlled_value_lists[list_name] ||= CvList.new(
      list_name,
      User.find(:username => RequestContext.get(:current_username))
    )
    @controlled_value_lists[list_name].lookup(value)
  end


  def self.verify_date_type(date)
    date_types = EnumerationValue.filter(
      :enumeration_id => Enumeration.find(:name => 'date_type').values[:id],
      :suppressed => 0,
    ).order(:position).to_a
    .map { |entry| entry.values[:value] }
    .reject { |value| value == 'range' }

    unless date_types.include? date['date_type']
      error_message = I18n.t('importer.error.invalid_date_type',
                             :date_type => date['date_type'],
                             :allowed => date_types,
                             :date => date.inspect)

      raise AccessionConverterInvalidDateTypeError, error_message
    end
  end

  def self.date_defaults
    {
      :label => 'other',
      :date_type => 'inclusive'
    }
  end


  def self.date_flip
    @date_flip ||= Proc.new {|val| val.sub(/^([0-9]{1,2})\/([0-9]{1,2})\/([0-9]{4})$/, '\2/\1/\3')}

    @date_flip
  end

  def self.normalize_boolean
    ASpaceImport::Utils.normalize_boolean
  end
end

class AccessionConverterError < StandardError; end;
class AccessionConverterInvalidDateTypeError < AccessionConverterError; end;
class AccessionConverterEventError < AccessionConverterError; end;
class AccessionConverterAgentModeConflictError < AccessionConverterError; end;
class AccessionConverterSubjectModeConflictError < AccessionConverterError; end;
class AccessionConverterInvalidAgentTypeError < AccessionConverterError; end;
class AccessionConverterInvalidTopContainerURIError < AccessionConverterError; end;
class AccessionConverterInvalidContainerProfileURIError < AccessionConverterError; end;
class AccessionConverterInvalidRecordIdError < AccessionConverterError; end;
class AccessionConverterTopContainerModeConflictError < AccessionConverterError; end;
class AccessionConverterDuplicateTopContainerBarcodeError < AccessionConverterError; end;
class AccessionConverterUnknownTopContainerBarcodeError < AccessionConverterError; end;
