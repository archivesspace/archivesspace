require 'spec_helper'

describe ResourcesController, type: :controller do
  def tree_doc(uri)
    controller.archivesspace.get_raw_record(uri)
  rescue RecordNotFound
    nil
  end

  def tree_docs_for(root, child)
    ["#{root.uri}/tree/root",
     "#{root.uri}/tree/waypoint__0",
     "#{root.uri}/tree/node_#{child.uri}",
     "#{root.uri}/tree/node_from_root_#{child.id}"].map { |uri| tree_doc(uri) }
  end

  def resource_tree(opts = {})
    resource = create(:resource, {publish: true}.merge(opts))
    child = create(:archival_object, publish: true, resource: {ref: resource.uri})
    grandchild = create(:archival_object, publish: true, resource: {ref: resource.uri}, parent: {ref: child.uri})
    [resource, child, grandchild]
  end

  def unpublish(record)
    record = JSONModel(record.class.record_type.intern).find(record.id)
    record.publish = false
    record.save
  end

  # Rewrite tree without repository field and pui_only type.
  def rewrite_as_legacy_tree_doc(uri, root)
    doc = {
      'id' => uri,
      'uri' => uri,
      'pui_parent_id' => root.uri,
      'publish' => 'true',
      'primary_type' => 'tree_root',
      'types' => ['pui'],
      'json' => ASUtils.to_json(tree_doc(uri))
    }

    update_solr([doc])
  end

  # The PUI indexer sends some deletes after its last commit of a round.
  # Committing them keeps the examples from failing on timing alone.
  def commit_solr
    update_solr({'commit' => {}})
  end

  def update_solr(body)
    response = Net::HTTP.post(URI("#{AppConfig[:solr_url]}/update?commit=true"),
                              body.to_json,
                              'Content-Type' => 'application/json')
    raise "Solr update failed: #{response.body}" unless response.code == '200'
  end

  before(:all) do
    @repo = create(:repo, repo_code: "tree_docs_#{Time.now.to_i}", publish: true)
    set_repo @repo
  end

  it 'writes tree documents for a published resource' do
    resource, child = resource_tree
    run_indexers

    expect(tree_docs_for(resource, child)).to all(be_truthy)
    expect(tree_doc("#{resource.uri}/ordered_records")).to be_truthy
  end

  it 'writes no tree documents for an unpublished resource' do
    resource, child = resource_tree(publish: false)
    run_indexers

    expect(tree_docs_for(resource, child)).to all(be_nil)
    expect(tree_doc("#{resource.uri}/ordered_records")).to be_nil
  end

  it 'removes tree documents when a resource is unpublished' do
    resource, child = resource_tree
    run_indexers
    expect(tree_docs_for(resource, child)).to all(be_truthy)

    resource = JSONModel(:resource).find(resource.id)
    resource.publish = false
    resource.save
    run_indexers

    expect(tree_docs_for(resource, child)).to all(be_nil)
    expect(tree_doc("#{resource.uri}/ordered_records")).to be_nil
  end

  it 'removes tree documents when a resource is suppressed' do
    resource, child = resource_tree
    run_indexers
    expect(tree_docs_for(resource, child)).to all(be_truthy)

    resource.set_suppressed(true)
    run_indexers

    expect(tree_docs_for(resource, child)).to all(be_nil)
  end

  it 'removes tree documents when a digital object is unpublished' do
    digital_object = create(:digital_object, publish: true)
    child = create(:digital_object_component, publish: true, digital_object: {ref: digital_object.uri})
    create(:digital_object_component, publish: true, digital_object: {ref: digital_object.uri}, parent: {ref: child.uri})
    run_indexers
    expect(tree_docs_for(digital_object, child)).to all(be_truthy)

    digital_object = JSONModel(:digital_object).find(digital_object.id)
    digital_object.publish = false
    digital_object.save
    run_indexers

    expect(tree_docs_for(digital_object, child)).to all(be_nil)
  end

  it 'removes tree documents when their repository is unpublished' do
    repo = create(:repo, repo_code: "tree_docs_unpub_#{Time.now.to_i}", publish: true)
    set_repo repo
    resource, child = resource_tree
    run_indexers
    expect(tree_docs_for(resource, child)).to all(be_truthy)

    repo = JSONModel(:repository).find(repo.id)
    repo.publish = false
    repo.save
    run_indexers

    expect(tree_docs_for(resource, child)).to all(be_nil)
  ensure
    set_repo @repo
  end

  it 'removes the tree documents of a component that is unpublished in a published resource', :aggregate_failures do
    resource, child, grandchild = resource_tree
    run_indexers
    expect(tree_docs_for(resource, child)).to all(be_truthy)

    unpublish(child)
    run_indexers
    commit_solr

    expect(tree_doc("#{resource.uri}/tree/root")).to be_truthy
    expect(Array(tree_doc("#{resource.uri}/tree/waypoint__0")).map { |node| node['uri'] }).not_to include(child.uri)
    expect(tree_doc("#{resource.uri}/tree/node_#{child.uri}")).to be_nil
    expect(tree_doc("#{resource.uri}/tree/waypoint_#{child.uri}_0")).to be_nil
    expect(tree_doc("#{resource.uri}/tree/node_from_root_#{child.id}")).to be_nil
    expect(tree_doc("#{resource.uri}/tree/node_from_root_#{grandchild.id}")).to be_nil
  end

  it 'removes the waypoint of a component whose children are all unpublished', :aggregate_failures do
    resource, child, grandchild = resource_tree
    run_indexers
    expect(tree_doc("#{resource.uri}/tree/waypoint_#{child.uri}_0")).to be_truthy

    unpublish(grandchild)
    run_indexers
    commit_solr

    expect(tree_doc("#{resource.uri}/tree/node_#{child.uri}")).to be_nil
    expect(tree_doc("#{resource.uri}/tree/waypoint_#{child.uri}_0")).to be_nil
    expect(tree_doc("#{resource.uri}/tree/node_from_root_#{grandchild.id}")).to be_nil
  end

  it 'removes tree documents written before the fix when their repository is unpublished', :aggregate_failures do
    repo = create(:repo, repo_code: "tree_docs_legacy_#{Time.now.to_i}", publish: true)
    set_repo repo
    resource, _child = resource_tree
    run_indexers
    rewrite_as_legacy_tree_doc("#{resource.uri}/tree/root", resource)
    expect(tree_doc("#{resource.uri}/tree/root")).to be_truthy

    unpublish(repo)
    run_indexers
    commit_solr

    expect(tree_doc("#{resource.uri}/tree/root")).to be_nil
  ensure
    set_repo @repo
  end
end
