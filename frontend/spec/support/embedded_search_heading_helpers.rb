# frozen_string_literal: true

module EmbeddedSearchHeadingHelpers
  # @param section_id [String] id of the embedded search <section>
  # @param heading [String] heading text
  def expect_embedded_search_heading(section_id, heading:)
    bar = find("##{section_id} > .subrecord-form-heading")
    heading_element = bar.find('h3')
    link = bar.find(:xpath, './a')

    aggregate_failures do
      expect(heading_element[:id]).to be_present
      expect(heading_element.text(:all).squish).to eq(heading)
      expect(heading_element).not_to have_css('a', visible: :all)
      expect(link.text(:all).squish).to eq('Go to Search Results')
      expect(link[:'aria-describedby']).to eq(heading_element[:id])
    end
  end
end
