# frozen_string_literal: true

require "rails_helper"

RSpec.describe Components::Directory::PartnerRow, type: :component do
  let(:partner) { build_stubbed(:partner, name: "Riverside Community Hub") }

  it "renders the partner image when an image URL is present" do
    allow(partner).to receive(:image_url).with(:thumb).and_return("/uploads/partner-logo.jpg")

    render_inline(described_class.new(partner:))

    expect(page).to have_css("img[src='/uploads/partner-logo.jpg'][alt=''][class~='size-11'][class~='object-contain']")
    expect(page).to have_no_text("RC")
  end

  it "renders the partner initials when the image URL is blank" do
    allow(partner).to receive(:image_url).with(:thumb).and_return(nil)

    render_inline(described_class.new(partner:))

    expect(page).to have_css("div.rounded-full", text: "RC")
    expect(page).to have_no_css("img")
  end
end
