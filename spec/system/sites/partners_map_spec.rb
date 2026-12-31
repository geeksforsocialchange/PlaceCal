# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Partners map", type: :system do
  let(:ward) { create(:riverside_ward) }
  let(:site) { create(:site, slug: "riverside", theme: "pink") }

  before { create(:sites_neighbourhood, site:, neighbourhood: ward) }

  def add_partner(name, latitude, longitude)
    create(:partner, name:, address: create(:address, neighbourhood: ward, latitude:, longitude:))
  end

  def visit_partners
    visit "http://#{site.slug}.lvh.me:#{Capybara.current_session.server.port}/partners"
    map = find("[role='region'][aria-label='#{I18n.t('components.map.places')}']")
    map.scroll_to :center
    map
  end

  def luminance(rgb)
    rgb.scan(/\d+/).first(3).map { |channel| channel.to_i / 255.0 }
       .map { |c| c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055)**2.4 }
       .zip([0.2126, 0.7152, 0.0722]).sum { |c, weight| c * weight }
  end

  def contrast_ratio(first, second)
    lighter, darker = [first, second].map { luminance(it) }.sort.reverse
    (lighter + 0.05) / (darker + 0.05)
  end

  it "groups nearby partners into a cluster that splits into single places with links" do
    nearby = add_partner("Nearby Place One", 53.480, -2.240)
    add_partner("Nearby Place Two", 53.481, -2.241)
    add_partner("Nearby Place Three", 53.482, -2.242)
    add_partner("Far Away Place", 54.5, -2.5)

    map = visit_partners

    cluster = map.find(".leaflet-marker-icon.cluster-marker", wait: 15)
    label = I18n.t("components.map.cluster.other", count: 3)
    expect(cluster).to have_css(".sr-only", text: label)
    expect(cluster["aria-label"]).to eq(label)
    expect(cluster["tabindex"]).to be_nil
    expect(cluster["role"]).not_to eq("button")
    expect(map).to have_no_css(".leaflet-marker-icon[tabindex], .leaflet-marker-icon[role='button']")
    expect(JSON.parse(map["data-leaflet-args-value"])["styleUrl"]).to eq("/map-styles/pink.json")

    cluster.click

    expect(map).to have_css("img.leaflet-marker-icon[alt='Nearby Place One']", wait: 15)
    expect(map).to have_css("img.leaflet-marker-icon[alt='Nearby Place Two']")
    expect(map).to have_css("img.leaflet-marker-icon[alt='Nearby Place Three']")
    expect(map).to have_no_css(".leaflet-marker-icon[tabindex], .leaflet-marker-icon[role='button']")

    map.find("img.leaflet-marker-icon[alt='Nearby Place One']").click

    popup = map.find(".leaflet-popup-content", wait: 5)
    expect(popup).to have_link("Nearby Place One", href: "/partners/#{nearby.id}")

    5.times { map.find(".leaflet-control-zoom-out").click }

    expect(map).to have_css(".leaflet-marker-icon.cluster-marker", wait: 15)
    expect(map).to have_no_css(".leaflet-marker-icon[tabindex], .leaflet-marker-icon[role='button']")
  end

  it "keeps a link to every partner at the same address" do
    shared_address = create(:address, neighbourhood: ward, latitude: 53.5, longitude: -1.5)
    first = create(:partner, name: "Shared Place One", address: shared_address)
    second = create(:partner, name: "Shared Place Two", address: shared_address)

    map = visit_partners
    map.find("img.leaflet-marker-icon[alt='Shared Place One, Shared Place Two']", wait: 15).click

    popup = map.find(".leaflet-popup-content", wait: 5)
    expect(popup).to have_link("Shared Place One", href: "/partners/#{first.id}")
    expect(popup).to have_link("Shared Place Two", href: "/partners/#{second.id}")
  end

  {
    "transdimension" => "transdimension",
    "mossley" => "blue.json"
  }.each do |theme, style|
    it "keeps clusters readable on the #{theme} theme" do
      site.update!(theme:)
      add_partner("Nearby Place One", 53.480, -2.240)
      add_partner("Nearby Place Two", 53.481, -2.241)
      add_partner("Nearby Place Three", 53.482, -2.242)
      add_partner("Far Away Place", 54.5, -2.5)

      map = visit_partners

      expect(JSON.parse(map["data-leaflet-args-value"])["styleUrl"]).to include(style)
      map.find(".leaflet-marker-icon.cluster-marker", wait: 15)
      colors = page.evaluate_script(<<~JS)
        (() => {
          const style = getComputedStyle(document.querySelector(".cluster-marker"));
          const resolve = (property) => {
            const probe = document.createElement("span");
            probe.style.backgroundColor = `var(${property})`;
            document.body.appendChild(probe);
            const value = getComputedStyle(probe).backgroundColor;
            probe.remove();
            return value;
          };
          return {
            background: style.backgroundColor,
            color: style.color,
            themeBackground: resolve("--color-foreground"),
            themeColor: resolve("--color-background"),
          };
        })()
      JS
      expect(colors["background"]).to eq(colors["themeBackground"])
      expect(colors["color"]).to eq(colors["themeColor"])
      expect(contrast_ratio(colors["background"], colors["color"])).to be >= 4.5
    end
  end
end
