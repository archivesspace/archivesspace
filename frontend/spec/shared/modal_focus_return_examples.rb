# frozen_string_literal: true

# Contexts that include these examples define:
#   open_modal      - opens the modal under test and waits until it is shown
#   modal_selector  - (let) CSS selector for the open modal
#   opener_selector - (let) CSS selector for the element that should regain
#                     focus on close
RSpec.shared_examples 'returning focus to the modal opener' do
  context 'when closed with the close button' do
    it 'focuses the opener' do
      open_modal
      within(modal_selector) { find('.modal-header button.close').click }

      expect(page).to have_no_css(modal_selector)
      expect(page).to have_css(opener_selector, focused: true)
    end
  end

  context 'when dismissed with Escape' do
    it 'focuses the opener' do
      open_modal
      page.send_keys(:escape)

      expect(page).to have_no_css(modal_selector)
      expect(page).to have_css(opener_selector, focused: true)
    end
  end
end
