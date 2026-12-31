# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Directory cluster map", :normal_island_data, type: :system do
  before do
    # Keep the page's cached location list in sync with this example's partners.
    Rails.cache.delete(DirectoryCache.key("partner_locations"))
    3.times do |number|
      create(
        :partner,
        name: "Clustered Place #{number + 1}",
        address: create(:address, latitude: 53.48, longitude: -2.24, neighbourhood: millbrook_site.neighbourhoods.first)
      )
    end
  end

  {
    "the homepage" => -> { "/" },
    "a partnership page" => -> { "/partnerships/#{millbrook_site.slug}" }
  }.each do |name, path|
    it "loads Leaflet and marker clustering from the CDN and renders accessible clusters on #{name}" do
      visit public_url(instance_exec(&path))

      map = find("[data-controller~='cluster-map']", visible: :all)
      map.scroll_to :center
      expect(map).to have_css(".leaflet-control-zoom-in[title='#{I18n.t('components.map.zoom_in')}']", wait: 15)
      expect(map).to have_css(".leaflet-gl-layer[aria-hidden='true']", visible: :all, wait: 15)
      expect(map).to have_css(".leaflet-marker-icon.cluster-marker[tabindex='0'][role='button']", wait: 15)
      expect(map).to have_css(
        ".leaflet-marker-icon.cluster-marker .sr-only",
        text: I18n.t("components.map.cluster.other", count: 3),
        visible: :all,
        wait: 15
      )
    end
  end

  it "shows a partner's name in its popup exactly as typed", :aggregate_failures do
    name = %(Tea & Cake <img src=x onerror="window.injected = true">)
    Partner.find_by!(name: "Clustered Place 1").update!(name:)
    Partner.where(name: ["Clustered Place 2", "Clustered Place 3"]).destroy_all
    visit public_url("/partnerships/#{millbrook_site.slug}")

    find(".leaflet-marker-icon[title*='Tea & Cake']").click

    expect(page).to have_css(".leaflet-popup-content a", text: name, exact_text: true)
    expect(page.evaluate_script("window.injected")).to be_nil
  end
end
