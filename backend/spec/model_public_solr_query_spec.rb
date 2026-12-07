require 'spec_helper'

describe PublicSolrQuery do
  def expect_rewrites(cases)
    cases.each do |query, expected|
      expect(PublicSolrQuery.rewrite(query)).to eq(expected), query
    end
  end

  it 'maps fields with unpublished content to their published fields' do
    expect_rewrites(
      'notes:x' => 'notes_published:x',
      'fullrecord:x' => 'fullrecord_published:x',
      'agents:"Smith, Jane"' => 'published_agents:"Smith, Jane"',
      'agents_text:x' => 'published_agents_u_stext:x',
      'agent_uris:"/agents/people/1"' => 'published_agent_uris:"/agents/people/1"',
      'creators:x' => 'published_creators_u_sstr:x',
      'creators_text:x' => 'published_creators_u_stext:x'
    )
  end

  it 'maps field names at any depth and after operators' do
    expect_rewrites(
      'title:(notes:x)' => 'title:(notes_published:x)',
      'title:(subjects_text:(notes:x))' => 'title:(subjects_text:(notes_published:x))',
      'title:(-notes:x* OR notes:/x.*/)' => 'title:(-notes_published:x* OR notes_published:/x.*/)',
      '+notes:x !agents_text:y' => '+notes_published:x !published_agents_u_stext:y'
    )
  end

  it 'reads field names as Lucene unescapes them' do
    expect_rewrites(
      'no\\tes:x' => 'notes_published:x',
      '\\u006eotes:x' => 'notes_published:x',
      'notes :x' => 'notes_published :x',
      "notes\t:x" => "notes_published\t:x"
    )
  end

  it 'keeps public field names and values' do
    expect_rewrites(
      'title:x' => 'title:x',
      'publish:true AND (primary_type:resource )' => 'publish:true AND (primary_type:resource )',
      '*:*' => '*:*',
      'title:x\\:notes' => 'title:x\\:notes',
      'notes x' => 'notes x',
      '' => ''
    )
  end

  it 'reads no field names inside phrases and ranges' do
    expect_rewrites(
      'title:"notes:x"' => 'title:"notes:x"',
      '"a \\" notes:x"' => '"a \\" notes:x"',
      'years:[1900 TO *] AND resource:"/repositories/2/resources/1"' => 'years:[1900 TO *] AND resource:"/repositories/2/resources/1"',
      'years:[1 TO "]notes:x"]' => 'years:[1 TO "]notes:x"]'
    )
  end

  it 'reads field names after an unclosed quote or bracket' do
    expect_rewrites(
      '"x notes:y' => '"x notes_published:y',
      '[x notes:y' => '[x notes_published:y',
      '{x notes:y' => '{x notes_published:y',
      '["x [notes:y]' => '["x [notes_published:y]'
    )
  end

  it 'keeps a colon after a word that is no field name as text' do
    expect_rewrites(
      'Series 2: Photographs' => 'Series 2\\: Photographs',
      'title:(Re : letters)' => 'title:(Re \\: letters)',
      'a&&notes:x' => 'a&&notes\\:x',
      '_query_:"x"' => '_query_\\:"x"',
      '\\uD800otes:x' => '\\uD800otes\\:x'
    )
  end

  it 'rejects staff only fields and local params' do
    ['created_by:x', 'title:(json:x)', 'notes:x OR last_modified_by:y', 'jso\\n:x', '{!lucene}notes:x', 'x {!term f=notes}y'].each do |query|
      expect { PublicSolrQuery.rewrite(query) }.to raise_error(BadParamsException), query
    end
  end
end
