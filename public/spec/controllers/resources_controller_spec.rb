require 'spec_helper'

describe ResourcesController, type: :controller do
  render_views

  before(:all) do
    @fv_thumbnail_uri = 'https://www.archivesspace.org/demos/Congreave%20E-4/ms292_008.jpg'
    @fv_master_uri = 'https://www.archivesspace.org/demos/Congreave%20E-4/ms292_008.jpg'
    @fv_caption = 'digital_object_with_thumbnail caption'

    @repo = create(:repo, repo_code: "resources_test_#{Time.now.to_i}",
                   publish: true)
    set_repo @repo
    @accession = create(:accession,
                        collection_management: build(:collection_management))
    @digital_object = create(:digital_object)
    @digital_object_with_thumbnail = create(:digital_object,
                                            publish: true,
                                            title: 'Digital object with representative file version',
                                            :file_versions => [
                                              build(:file_version, {
                                                :publish => true,
                                                :is_display_thumbnail => true,
                                                :file_format_name => 'jpeg',
                                                :file_uri => @fv_thumbnail_uri,
                                                :use_statement => 'image-thumbnail',
                                                :xlink_show_attribute => 'embed',
                                              }),
                                              build(:file_version, {
                                                :publish => true,
                                                :is_display_link => true,
                                                :file_uri => @fv_master_uri,
                                                :caption => @fv_caption,
                                                :use_statement => 'image-service'
                                              })
                                            ]
    )
    @resource = create(:resource, publish: true,
                       instances: [build(:instance_digital, digital_object: { ref: @digital_object.uri })])

    @resource_with_rep_instance = create(:resource,
                                         publish: true,
                                         title: "Resource with representative file version",
                                         instances: [build(:instance_digital,
                                                           digital_object: {'ref' => @digital_object_with_thumbnail.uri},
                                                           is_representative: true
                                                     )]
    )
    @resource_with_rep_instance_2 = create(:resource,
                                           publish: true,
                                           title: "Yet another Resource with representative file version",
                                           instances: [build(:instance_digital,
                                                             digital_object: {'ref' => @digital_object_with_thumbnail.uri},
                                                             is_representative: true
                                                       )]
    )
    @unpublished_resource = create(:resource)
    @unpublished_resource_child = create(:archival_object,
                                         publish: true, resource: { ref: @unpublished_resource.uri })

    subject = create(:subject, terms: [build(:term, {term: 'Term 1', term_type: 'temporal'}), build(:term, term: 'Term 2')])
    @resource_with_subj = create(:resource, title: "Resource with Subject from Controller",
                                 publish: true,
                                 instances: [build(:instance_digital)],
                                 subjects: [{'ref' => subject.uri}])

    @a1 = create(:archival_object,
                 publish: true, resource: { ref: @resource.uri })
    @a2 = create(:archival_object,
                 publish: true, resource: { ref: @resource.uri })
    @a3 = create(:archival_object,
                 publish: true, resource: { ref: @resource.uri })

    archival_objects = [ @a1, @a2, @a3 ]
    @grandchildren = (0..10).map do |i|
      create(:archival_object,
             publish: true,
             resource: { ref: @resource.uri },
             parent: { ref: archival_objects[i/4].uri })
    end

    @great_grandchildren = @grandchildren.map do |gc|
      (0..3).map do
        create(:archival_object,
               publish: true,
               resource: { ref: @resource.uri },
               parent: { ref: gc.uri })
      end
    end.flatten

    run_indexers
  end

  it 'should show the published resources' do
    expect(get(:index)).to have_http_status(200)
    results = assigns(:results)
    expect(results['total_hits']).to be > 3
  end

  it 'should display subjects organized by type' do
    get(:show, params: {rid: @repo.id, id: @resource_with_subj.id})

    expect(response.body).to match('Temporal')
    expect(response.body).to match('Term 1 -- Term 2')
  end

  describe 'Tree Node Actions' do
    it 'should get the tree root' do
      get(:tree_root, params: { rid: @repo.id, id: @resource.id })
      expect(response.status).to eq(200)
    end

    it 'should return a 404 when it cannot find the tree root' do
      get(:tree_root, params: { rid: @repo.id, id: 'notaId' })
      expect(response.status).to eq(404)
    end

    it 'should get the tree node for an Archival Object' do
      get(:tree_node, params: { rid: @repo.id, id: @resource.id,
                                node: @a1.uri })
      expect(response.status).to eq(200)
    end

    it 'should return a 404 when it cannot find the Node' do
      get(:tree_node, params: { rid: @repo.id, id: @resource.id,
                                node: @resource.uri })
      expect(response.status).to eq(404)
    end

    it 'should get the tree waypoint for an Archival Object' do
      get(:tree_waypoint, params: { rid: @repo.id, id: @resource.id,
                                    node: nil, offset: 0 })
      expect(response.status).to eq(200)
    end

    it 'should return a 404 when it cannot find the tree waypoint' do
      get(:tree_waypoint, params: { rid: @repo.id, id: @resource.id,
                                    node: @resource.uri, offset: 100 })
      expect(response.status).to eq(404)
    end

    it 'should get the tree node from the root ' do
      get(:tree_node_from_root, params: { rid: @repo.id, id: @resource.id,
                                          node_ids: [@a1, @a2, @a3].map(&:id) })
      expect(response.status).to eq(200)
    end

    it 'should return a 404 when it cannot find the tree node from root' do
      get(:tree_node_from_root, params: { rid: @repo.id, id: @resource.id,
                                          node_ids: ['notaId'] })
      expect(response.status).to eq(404)
    end

    it 'should return a 404 for the tree of an unpublished resource' do
      params = { rid: @repo.id, id: @unpublished_resource.id }
      get(:tree_root, params: params)
      expect(response.status).to eq(404)
      get(:tree_waypoint, params: params.merge(node: nil, offset: 0))
      expect(response.status).to eq(404)
      get(:tree_node, params: params.merge(node: @unpublished_resource_child.uri))
      expect(response.status).to eq(404)
      get(:tree_node_from_root, params: params.merge(node_ids: [@unpublished_resource_child.id]))
      expect(response.status).to eq(404)
    end

    it 'should get the waypoint records' do
      get(:waypoints, params: { rid: @repo.id, id: @resource.id, urls: [@a1.uri, @a2.uri] })
      expect(response.status).to eq(200)
      expect(JSON.parse(response.body).keys).to contain_exactly(@a1.uri, @a2.uri)
    end

    it 'should return a 400 for waypoint URIs other than resources and archival objects' do
      get(:waypoints, params: { rid: @repo.id, id: @resource.id, urls: [@a1.uri, "#{@resource.uri}/tree/root"] })
      expect(response.status).to eq(400)
    end
  end

  describe "show action" do
    it 'displays a thumbnail' do
      get(:show, params: {rid: @repo.id, id: @resource_with_rep_instance.id})

      expect(response).to render_template("shared/_thumbnail")
      page = Capybara.string(response.body)

      expect(page).to have_css(".pui-thumbnail img[src='#{@fv_thumbnail_uri}']")
      # links to the digital object record, not to a file version
      expect(page).to have_css(".pui-thumbnail a[href$='#{@digital_object_with_thumbnail.uri}']")
      # the display link's caption, as the display thumbnail has none
      page.find(:css, '.pui-thumbnail .pui-thumbnail-caption') do |fc|
        expect(fc.text).to have_content(@fv_caption)
      end
    end
  end

  describe 'infinite action' do
    it 'should return a 404 when it cannot find the resource' do
      get(:infinite, params: { rid: @repo.id, id: 'notaId' })
      expect(response.status).to eq(404)
    end
  end

  describe 'index action for a repository with no published resources' do
    before(:all) do
      @empty_repo = create(:repo, repo_code: "resources_empty_test_#{Time.now.to_i}",
                           publish: true)
      run_indexers
    end

    let(:listing_url) { "http://test.host/repositories/#{@empty_repo.id}/resources" }

    it 'redirects to the repository rather than back to the empty listing' do
      request.env['HTTP_REFERER'] = listing_url

      get(:index, params: { rid: @empty_repo.id })

      expect(response).to have_http_status(302)
      expect(response.location).not_to eq(listing_url)
      expect(response).to redirect_to("/repositories/#{@empty_repo.id}")
    end

    it 'still returns a visitor to the page they arrived from' do
      request.env['HTTP_REFERER'] = 'http://test.host/repositories'

      get(:index, params: { rid: @empty_repo.id })

      expect(response).to redirect_to('http://test.host/repositories')
    end

    it 'keeps the proxy prefix on the fallback when the PUI is mounted under one' do
      allow(AppConfig).to receive(:[]).and_call_original
      allow(AppConfig).to receive(:[]).with(:public_proxy_prefix).and_return('/aspace/')

      request.env['HTTP_REFERER'] = listing_url

      get(:index, params: { rid: @empty_repo.id })

      expect(response).to redirect_to("/aspace/repositories/#{@empty_repo.id}")
    end
  end

  describe 'digitized action' do
    it 'displays tree breadcrumbs for digital objects linked to more than one Resource' do
      get(:digitized, params: {rid: @repo.id, id: @resource_with_rep_instance.id})

      page = Capybara.string(response.body)

      page.find(:css, ".recordrow[data-uri='#{@digital_object_with_thumbnail.uri}'] ol.result_linked_instances_tree li:first-of-type span.resource_name") do |span|
        expect(span).to have_content @resource_with_rep_instance.title
      end

      page.find(:css, ".recordrow[data-uri='#{@digital_object_with_thumbnail.uri}'] ol.result_linked_instances_tree li:last-of-type span.resource_name") do |span|
        expect(span).to have_content @resource_with_rep_instance_2.title
      end
    end
  end

  describe 'page parameter validation' do
    it 'responds 400 to a non-integer page instead of raising' do
      get(:index, params: {page: '2zzSearch'})

      expect(response).to have_http_status(:bad_request)
    end

    it 'responds 400 to a zero or negative page' do
      get(:index, params: {page: '0'})
      expect(response).to have_http_status(:bad_request)

      get(:index, params: {page: '-1'})
      expect(response).to have_http_status(:bad_request)
    end

    it 'responds 400 to a page key without a value' do
      # params: {page: nil} would send "page=", not a bare key
      request.query_string = 'page'
      get(:index)

      expect(response).to have_http_status(:bad_request)
    end

    it 'does not reject a valid page' do
      get(:index, params: {page: '1'})

      expect(response).not_to have_http_status(:bad_request)
    end
  end
end
