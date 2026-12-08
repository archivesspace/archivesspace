# frozen_string_literal: true

Then 'the top container appears linked in the modal' do
  within '#accessTopContainersModal' do
    expect(page).to have_css('#bulk_operation_results tbody tr', text: @uuid)
  end
end

When "the user views a top container's details" do
  within '#accessTopContainersModal' do
    find('.inline-tc-view-btn', match: :first).click
  end
end

When 'the user updates the barcode of a top container' do
  @new_barcode = SecureRandom.uuid
  within '#accessTopContainersModal' do
    find('.inline-tc-edit-btn', match: :first).click
  end
  within '#accessTopContainerSubModal' do
    fill_in 'Barcode', with: @new_barcode
    click_on 'Save Top Container'
  end
end

Then 'the updated barcode is reflected in the top container management view' do
  within '#accessTopContainersModal' do
    expect(page).to have_css('#bulk_operation_results tbody td.top-container-barcode', text: @new_barcode, wait: 30)
  end
end

When 'the user applies a bulk barcode update to the selected top containers' do
  @new_barcode = SecureRandom.uuid
  within '#accessTopContainersModal #bulk_operation_results tbody' do
    find('input[type="checkbox"]', match: :first).click
  end
  within '#accessTopContainersModal' do
    find('button', text: 'Bulk Operations', match: :first).click
  end
  find('#showBulkActionRapidBarcodeEntry').click
  within '#bulkActionBarcodeRapidEntryModal' do
    find('input[type="text"]').fill_in with: @new_barcode
    click_on 'Update 1 records'
  end
  within '#bulkActionBarcodeRapidEntryModal' do
    expect(page).to have_css('.alert-success')
  end
end

Then 'the affected top containers reflect the updated barcode' do
  visit "#{STAFF_URL}/top_containers/#{@top_container_id}/edit"
  expect(page).to have_field('Barcode', with: @new_barcode)
end

When 'the user opens the top container management panel' do
  button = '.access-top-containers-btn'

  # The button disables itself when the record's top containers are not indexed yet,
  # so wait for the same count it asks for, then reload.
  expect(page).to have_css(button, visible: :all)
  count_script = <<~JS
    const [btn, done] = arguments;
    $.getJSON(AS.app_prefix('top_containers/access_top_containers'), {
      record_uri: btn.dataset.recordUri,
      record_type: btn.dataset.recordType,
      count_only: true,
    }).then((data) => done(data.count), () => done(0));
  JS
  deadline = Time.now + 90
  until page.evaluate_async_script(count_script, find(button, visible: :all)).to_i.positive?
    raise 'Top containers of the record were not indexed in time' if Time.now > deadline

    sleep 2
  end
  page.refresh

  within '#other-dropdown' do
    find('.dropdown-toggle').click
  end

  find(button).click
end
