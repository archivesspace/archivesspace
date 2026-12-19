require 'spec_helper'

# The search actions of the individual record types, e.g. /agents/search
{
  AccessionsController => 'accession._plural',
  AgentsController => 'agent._plural',
  ClassificationsController => 'classification._plural',
  ObjectsController => 'record._plural',
  SubjectsController => 'subject._plural'
}.each do |controller_class, results_type|
  describe controller_class, type: :controller do
    render_views

    it 'shows the results of a search' do
      get(:search, params: { q: ['*'], op: ['OR'], field: [''], from_year: [''], to_year: [''] })

      expect(response).to have_http_status(200)
      expect(response).to render_template('search/search_results')
      expect(assigns(:results)['total_hits']).to be > 0
      expect(response.body).to include("Showing #{I18n.t(results_type)}:")
      expect(Nokogiri::HTML(response.body).css('.search-summary .searchterm').text).to eq('*')
    end
  end
end

describe 'Record type search routes', type: :routing do
  %w(accessions agents classifications objects subjects).each do |type|
    it "routes /#{type}/search to the search action" do
      expect(get: "/#{type}/search").to route_to("#{type}#search")
    end
  end

  it 'routes a subject id to the show action' do
    expect(get: '/subjects/1').to route_to('subjects#show', slug_or_id: '1')
  end

  context 'when human readable URLs are enabled' do
    around do |example|
      original = AppConfig[:use_human_readable_urls]
      AppConfig[:use_human_readable_urls] = true
      Rails.application.reload_routes!
      example.run
    ensure
      AppConfig[:use_human_readable_urls] = original
      Rails.application.reload_routes!
    end

    %w(accessions agents classifications objects subjects).each do |type|
      it "routes /#{type}/search to the search action" do
        expect(get: "/#{type}/search").to route_to("#{type}#search")
      end
    end

    %w(accessions agents classifications subjects).each do |type|
      it "routes a slug under /#{type} to the show action" do
        expect(get: "/#{type}/a_slug").to route_to("#{type}#show", slug_or_id: 'a_slug')
      end
    end
  end
end
