require 'spec_helper'

describe "AdvancedQueryString" do

  it "can support day precision with greater-than comparator" do
    query = {"field": "create_time", "value": "1911-03-01", "comparator": "greater_than", "jsonmodel_type": "date_field_query", "precision": "day", "negated": false}
    advancedQueryString = AdvancedQueryString.new(query)
    expect(advancedQueryString.to_solr_s).to match /create_time:\[1911-03-01T\d{2}:00:00Z\+1DAY TO \*\]/
  end

  it "can support day precision with lesser-than comparator" do
    query = {"field": "create_time", "value": "1911-03-01", "comparator": "lesser_than", "jsonmodel_type": "date_field_query", "precision": "day", "negated": false}
    advancedQueryString = AdvancedQueryString.new(query)
    expect(advancedQueryString.to_solr_s).to match /create_time:\[\* TO 1911-03-01T\d{2}:00:00Z-1MILLISECOND\]/
  end

  it "can support day precision with equal comparator" do
    query = {"field": "create_time", "value": "1911-03-01", "comparator": "equal", "jsonmodel_type": "date_field_query", "precision": "day", "negated": false}
    advancedQueryString = AdvancedQueryString.new(query)
    expect(advancedQueryString.to_solr_s).to match /create_time:\[1911-03-01T\d{2}:00:00Z TO 1911-03-01T\d{2}:00:00Z\+1DAY-1MILLISECOND\]/
  end

  it "can support month precision with greater-than comparator" do
    query = {"field": "create_time", "value": "1911-03", "comparator": "greater_than", "jsonmodel_type": "date_field_query", "precision": "month", "negated": false}
    advancedQueryString = AdvancedQueryString.new(query)
    expect(advancedQueryString.to_solr_s).to match /create_time:\[1911-03-01T\d{2}:00:00Z\+1MONTH TO \*\]/
  end

  it "can support month precision with lesser-than comparator" do
    query = {"field": "create_time", "value": "1911-03", "comparator": "lesser_than", "jsonmodel_type": "date_field_query", "precision": "month", "negated": false}
    advancedQueryString = AdvancedQueryString.new(query)
    expect(advancedQueryString.to_solr_s).to match /create_time:\[\* TO 1911-03-01T\d{2}:00:00Z-1MILLISECOND\]/
  end

  it "can support month precision with equal comparator" do
    query = {"field": "create_time", "value": "1911-03", "comparator": "equal", "jsonmodel_type": "date_field_query", "precision": "month", "negated": false}
    advancedQueryString = AdvancedQueryString.new(query)
    expect(advancedQueryString.to_solr_s).to match /create_time:\[1911-03-01T\d{2}:00:00Z TO 1911-03-01T\d{2}:00:00Z\+1MONTH-1MILLISECOND\]/
  end

  it "can support year precision with greater-than comparator" do
    query = {"field": "create_time", "value": "1911", "comparator": "greater_than", "jsonmodel_type": "date_field_query", "precision": "year", "negated": false}
    advancedQueryString = AdvancedQueryString.new(query)
    expect(advancedQueryString.to_solr_s).to match /create_time:\[1911-01-01T\d{2}:00:00Z\+1YEAR TO \*\]/
  end

  it "can support year precision with lesser-than comparator" do
    query = {"field": "create_time", "value": "1911", "comparator": "lesser_than", "jsonmodel_type": "date_field_query", "precision": "year", "negated": false}
    advancedQueryString = AdvancedQueryString.new(query)
    expect(advancedQueryString.to_solr_s).to match /create_time:\[\* TO 1911-01-01T\d{2}:00:00Z-1MILLISECOND\]/
  end

  it "can support year precision with equal comparator" do
    query = {"field": "create_time", "value": "1911", "comparator": "equal", "jsonmodel_type": "date_field_query", "precision": "year", "negated": false}
    advancedQueryString = AdvancedQueryString.new(query)
    expect(advancedQueryString.to_solr_s).to match /create_time:\[1911-01-01T\d{2}:00:00Z TO 1911-01-01T\d{2}:00:00Z\+1YEAR-1MILLISECOND\]/
  end

  def field_query(field, value = 'x')
    {"field" => field, "value" => value, "jsonmodel_type" => "field_query", "negated" => false, "literal" => false}
  end

  it "escapes range bounds and keeps the open bound" do
    query = {"field" => "years", "from" => "*] OR (publish:true", "to" => nil, "jsonmodel_type" => "range_query"}
    expect(AdvancedQueryString.new(query).to_solr_s).to eq('years:[\*\] OR \(publish\:true TO *]')

    query = {"field" => "years", "from" => "1860", "to" => "1870", "jsonmodel_type" => "range_query"}
    expect(AdvancedQueryString.new(query).to_solr_s).to eq("years:[1860 TO 1870]")

    query = {"field" => "years", "from" => "*", "to" => "1870", "jsonmodel_type" => "range_query"}
    expect(AdvancedQueryString.new(query).to_solr_s).to eq("years:[* TO 1870]")
  end

  it "uses the uri field for a field name that is not a plain Solr field name" do
    ['foo) OR (bar', 'title:x', 'Title', '_query_'].each do |field|
      expect(AdvancedQueryString.new(field_query(field)).to_solr_s).to eq("uri:(x)"), field
    end
    expect(AdvancedQueryString.new(field_query('used_within_published_repository')).to_solr_s).to eq("used_within_published_repository:(x)")
  end

  it "uses the published text field for fullrecord and notes when unpublished content is protected" do
    {'fullrecord' => 'fullrecord_published', 'notes' => 'notes_published'}.each do |field, published_field|
      expect(AdvancedQueryString.new(field_query(field), protect_unpublished: true).to_solr_s).to eq("#{published_field}:(x)")
      expect(AdvancedQueryString.new(field_query(field)).to_solr_s).to eq("#{field}:(x)")
    end
  end
end
