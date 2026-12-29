# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Directory cluster map", :normal_island_data, type: :system do
  before do
    # Keep the page's cached location list in sync with this example's partners.
    Rails.cache.delete("directory/partner_locations")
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
      expect(map).to have_css(".leaflet-control-zoom-in[title='#{I18n.t('components.map.zoom_in')}']", wait: 2)
      expect(map).to have_css(".leaflet-gl-layer[aria-hidden='true']", visible: :all, wait: 2)
      expect(map).to have_css(
        ".leaflet-marker-icon.cluster-marker .sr-only",
        text: I18n.t("components.map.cluster.other", count: 3),
        visible: :all,
        wait: 2
      )
    end
  end
end
