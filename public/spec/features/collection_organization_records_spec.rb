require 'spec_helper'
require 'rails_helper'

describe 'Collection Organization records', js: true do
  before(:all) do
    @repo = create(:repo, repo_code: "collection_records_#{SecureRandom.hex(4)}")
    set_repo(@repo)

    @waypoint_size = Rails.configuration.infinite_records_waypoint_size

    # Both contexts' records are created here so the indexers run once.
    @deep_link_resource = create(:resource, publish: true)
    @deep_link_records = batch_create_archival_objects(2 * @waypoint_size, resource: @deep_link_resource)

    @observer_resource = create(:resource, publish: true)
    batch_create_archival_objects(2, resource: @observer_resource)

    run_indexers
  end

  context 'when an earlier waypoint contains a URI that starts with the deep-linked URI' do
    let(:resource) { @deep_link_resource }
    let(:target) { @deep_link_records.last }

    before do
      # Inject the prefix collision without depending on the IDs assigned by the database.
      # The root and lookalike land in waypoint 0; the real target lands in waypoint 2.
      # Stubs can't be set in before(:all), so this runs per example.
      ordered_uris = [resource.uri, "#{target.uri}0", *@deep_link_records.map(&:uri)]
      client = ArchivesSpaceClient.instance
      allow(client).to receive(:get_record).and_call_original
      allow(client).to receive(:get_record).with("#{resource.uri}/ordered_records")
        .and_return(double(json: { 'uris' => ordered_uris.map { |uri| { 'ref' => uri } } }))

      visit "#{resource.uri}/collection_organization#tree::archival_object_#{target.id}"
    end

    it 'loads the target record and brings it into view in the records pane' do
      # Without the stub the target still lands in waypoint 2, so the test
      # would pass on the unfixed code; prove the lookalike is in place.
      expect(find(".waypoint[data-waypoint-number='0']", visible: :all)['data-uris'])
        .to include("#{target.uri}0;")

      pane = find('#infinite-records-container')
      record = pane.find(".waypoint[data-waypoint-number='2'] .infinite-record-record[data-uri='#{target.uri}']")
      expect(page).to have_no_css('#records-loading-dialog[open]', visible: :all)

      expect(page.evaluate_script(<<~JS, pane, record)).to be(true)
        ((pane, record) => {
          const viewport = pane.getBoundingClientRect();
          const bounds = record.getBoundingClientRect();
          return bounds.top < viewport.bottom && bounds.bottom > viewport.top;
        })(...arguments)
      JS
    end
  end

  context 'when multiple intersecting entries share a waypoint in one observer delivery' do
    before do
      visit "#{@observer_resource.uri}/collection_organization"
      expect(page).to have_css('#infinite-records-container .infinite-record-record', count: 3)
    end

    it 'requests the shared waypoint once and still processes a later entry for another waypoint' do
      requested_waypoints = page.evaluate_script(<<~JS)
        (() => {
          const [first, duplicate, later] = document.querySelectorAll(
            '#infinite-records-container .infinite-record-record'
          );
          first.dataset.observeForWaypoints = '[1]';
          duplicate.dataset.observeForWaypoints = '[1]';
          later.dataset.observeForWaypoints = '[2]';

          // Record requests without fetching; deliver the entries together to avoid scroll timing.
          const requested = [];
          const queue = [];
          const records = Object.assign(Object.create(window.InfiniteRecords.prototype), {
            isOkToObserve: true,
            wpQueue: queue,
            wpQueueIsEmpty: () => queue.length === 0,
            renderWaypoints: numbers => requested.push(...numbers),
          });
          const observer = new IntersectionObserver(() => {});
          const entries = [first, duplicate, later].map(target => ({ target, isIntersecting: true }));
          records.waypointScrollHandler(entries, observer);
          return requested;
        })()
      JS

      expect(requested_waypoints).to eq([1, 2])
    end
  end
end
