require 'time'

class AdvancedQueryString
  PUBLIC_FIELDS = {
    'fullrecord' => 'fullrecord_published',
    'notes' => 'notes_published',
    'agents' => 'published_agents',
    'agents_text' => 'published_agents_u_stext',
    'agent_uris' => 'published_agent_uris',
    'creators' => 'published_creators_u_sstr',
    'creators_text' => 'published_creators_u_stext'
  }.freeze
  SOLR_FIELD_NAME = /\A[a-z][a-z0-9_]*\z/

  def self.public_field(field)
    field = AdvancedSearch.solr_field_for(field, protect_unpublished: true)
    field.nil? ? nil : PUBLIC_FIELDS.fetch(field.to_s, field)
  end

  def initialize(query, use_literal: false, protect_unpublished: false)
    @query = query.transform_keys { |k| k.to_s }
    @use_literal = use_literal
    @protect_unpublished = protect_unpublished
  end

  def to_solr_s
    return empty_solr_s if empty_search?
    if field.nil?
      "#{prefix}#{value}"
    else
      "#{prefix}#{field}:#{value}"
    end
  end

  private

  def use_literal?
    @use_literal
  end

  def empty_solr_s
    if negated?
      if date?
        "#{field}:[* TO *]"
      else
        "#{field}:['' TO *]"
      end
    else
      "(*:* NOT #{field}:*)"
    end
  end

  def prefix
    negated? ? "-" : ""
  end

  def field
    field = @protect_unpublished ? self.class.public_field(@query['field']) : AdvancedSearch.solr_field_for(@query['field'])
    return if field.nil?

    field.to_s.match?(SOLR_FIELD_NAME) ? field : 'uri'
  end

  def range_bound(bound)
    bound.nil? || bound == '*' ? '*' : solr_escape(bound.to_s)
  end

  def value
    if date?
      comparator = @query["comparator"]
      precision = @query["precision"].upcase
      date = JSONModel::Validations.normalise_date(@query["value"])
      time = Time.parse(date).utc.iso8601

      case comparator
      when "greater_than" then "[#{time}+1#{precision} TO *]"
      when "lesser_than" then "[* TO #{time}-1MILLISECOND]"
      when "equal" then "[#{time} TO #{time}+1#{precision}-1MILLISECOND]"
      end

    elsif @query["jsonmodel_type"] == "range_query"
      "[#{range_bound(@query["from"])} TO #{range_bound(@query["to"])}]"
    elsif @query["jsonmodel_type"] == "field_query" && (use_literal? || @query["literal"])
      "(\"#{solr_escape(@query['value'])}\")"
    else
      "(#{replace_reserved_chars(@query['value'].to_s)})"
    end
  end

  def empty_search?
    if @query["jsonmodel_type"] == "date_field_query"
      @query["comparator"] == "empty"
    elsif @query["jsonmodel_type"] == "boolean_field_query"
      false
    elsif @query["jsonmodel_type"] == "field_query"
      @query["comparator"] == "empty"
    elsif @query["jsonmodel_type"] == "range_query"
      false
    else
      raise "Unknown field query type: #{@query["jsonmodel_type"]}"
    end
  end

  def negated?
    @query['negated']
  end

  def date?
    @query["jsonmodel_type"] == "date_field_query"
  end


  SOLR_CHARS = '+-&|!(){}[]^"~*?:\\/'
  RESERVED_CHARS = ':'

  def solr_escape(s)
    pattern = Regexp.quote(SOLR_CHARS)
    s.gsub(/([#{pattern}])/, '\\\\\1')
  end

  def replace_reserved_chars(s)
    pattern = Regexp.quote(RESERVED_CHARS)
    s.gsub(/([#{pattern}])/, ' ')
  end
end
