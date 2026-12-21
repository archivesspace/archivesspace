require_relative 'ancestor_listing'
require_relative 'mixins/mixed_content_validatable'

class DigitalObjectComponent < Sequel::Model(:digital_object_component)
  include ASModel

  corresponds_to JSONModel(:digital_object_component)

  include Subjects
  include Extents
  include LangMaterials
  include MultilingualContent

  set_multilingual_fields :title, :label, :display_string
  include Dates
  include ExternalDocuments
  include Agents
  include TreeNodes
  include AutoGenerator
  include Notes
  include RightsStatements
  include ExternalIDs
  include FileVersions
  include ComponentsAddChildren
  include Events
  include Publishable
  include TouchRecords
  include MixedContentValidatable
  include Thumbnails::FromFileVersions

  enable_suppression

  agent_role_enum("linked_agent_role")
  agent_relator_enum("linked_agent_archival_record_relators")

  tree_record_types :digital_object, :digital_object_component

  set_model_scope :repository


  auto_generate :property => :display_string,
                :generator => proc { |json|
                  DigitalObjectComponent.produce_display_string(json)
                }

  auto_generate :property => :slug,
                :generator => proc { |json|
                  if AppConfig[:use_human_readable_urls]
                    if json["is_slug_auto"]
                      AppConfig[:auto_generate_slugs_with_id] ?
                        SlugHelpers.id_based_slug_for(json, DigitalObjectComponent) :
                        SlugHelpers.name_based_slug_for(json, DigitalObjectComponent)
                    else
                      json["slug"]
                    end
                  end
                }


  def self.produce_display_string(json)
    display_string = json['title'] || json['label'] || ""

    date_label = json.has_key?('dates') && json['dates'].length > 0 ?
                  json['dates'].map do |date|
                    if date['expression']
                      date['date_type'] == 'bulk' ? "#{I18n.t("date_type_bulk.bulk")}: #{date['expression']}" : date['expression']
                    elsif date['begin'] and date['end']
                      date['date_type'] == 'bulk' ? "#{I18n.t("date_type_bulk.bulk")}: #{date['begin']} - #{date['end']}" : "#{date['begin']} - #{date['end']}"
                    else
                      date['date_type'] == 'bulk' ? "#{I18n.t("date_type_bulk.bulk")}: #{date['begin']}" : date['begin']
                    end
                  end.join(', ') : false

    display_string += ", " if json['title'] && date_label
    display_string += date_label if date_label

    display_string
  end

  def self.sequel_to_jsonmodel(objs, opts = {})
    jsons = super
    AncestorListing.add_ancestors(objs, jsons)
    jsons
  end

  def validate
    validates_unique([:root_record_id, :component_id],
                     :message => "A Digital Object Component ID must be unique to its Digital Object")
    map_validation_to_json_property([:root_record_id, :component_id], :component_id)
    validate_mixed_content_field()
    super
  end

  # A component can supply the thumbnail of the records linking its Digital Object (ANW-3057), so
  # those are reindexed too
  def self.touch_records(obj)
    owners = DigitalObject[obj.root_record_id].instance_owner_ids
    [
      { type: DigitalObject, ids: [obj.root_record_id] },
      { type: Resource, ids: (DigitalObject.instance_owners_root_records(obj.root_record_id) + owners[:resource_id]).uniq },
      { type: Accession, ids: owners[:accession_id] },
      { type: ArchivalObject, ids: owners[:archival_object_id] }
    ]
  end
end
