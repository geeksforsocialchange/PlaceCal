# frozen_string_literal: true

require "rails_helper"

RSpec.describe Components::Shared::Map, type: :phlex do
  let(:points) { [{ lat: 53.4808, lon: -2.2426, name: "Test Place", id: 1 }] }

  it "renders nothing when points are nil" do
    render_inline(described_class.new(points: nil))
    expect(page.text).to be_empty
  end

  it "renders nothing when points are empty" do
    render_inline(described_class.new(points: []))
    expect(page.text).to be_empty
  end

  it "renders a div with leaflet controller when points present" do
    render_inline(described_class.new(points:))
    expect(page).to have_css('[data-controller="leaflet"]')
  end

  it "is a region named after its one place" do
    render_inline(described_class.new(points:))
    expect(page).to have_css("[role='region'][aria-label='#{I18n.t('components.map.place', name: 'Test Place')}']")
  end

  it "is a region named for the places on the page when it shows several" do
    render_inline(described_class.new(points: points + [{ lat: 53.5, lon: -2.3, name: "Other Place", id: 2 }]))
    expect(page).to have_css("[role='region'][aria-label='#{I18n.t('components.map.places')}']")
  end

  it "gives markers their place's name and the zoom buttons translated names" do
    render_inline(described_class.new(points:))
    args = JSON.parse(page.find("[data-leaflet-args-value]")["data-leaflet-args-value"])
    expect(args["markers"].first["label"]).to eq("Test Place")
    expect(args.values_at("zoomIn", "zoomOut")).to eq([I18n.t("components.map.zoom_in"), I18n.t("components.map.zoom_out")])
  end

  it "passes translated cluster labels for a map of several places" do
    clustered_points = [
      { lat: 53.4808, lon: -2.2426, name: "Test Place", id: 1 },
      { lat: 53.5, lon: -2.3, name: "Other Place", id: 2 },
      { lat: 53.51, lon: -2.31, name: "Third Place", id: 3 }
    ]
    render_inline(described_class.new(points: clustered_points))
    args = JSON.parse(page.find("[data-leaflet-args-value]")["data-leaflet-args-value"])
    expect(args.values_at("clusterOne", "clusterOther"))
      .to eq([I18n.t("components.map.cluster.one"), I18n.t("components.map.cluster.other")])
    expect(args["markers"].pluck("label")).to eq(["Test Place", "Other Place", "Third Place"])
  end

  it "sets the leaflet args data attribute" do
    render_inline(described_class.new(points:))
    expect(page).to have_css("[data-leaflet-args-value]")
  end

  it "passes style to the map helper" do
    render_inline(described_class.new(points:, style: :multi))
    args = JSON.parse(page.find("[data-leaflet-args-value]")["data-leaflet-args-value"])
    expect(args["styleClass"]).to eq(MapHelper::MULTIPLE_CLASSES)
  end

  it "groups colocated points into a single marker" do
    colocated_points = [
      { lat: 53.4808, lon: -2.2426, name: "Place A", id: 1 },
      { lat: 53.4808, lon: -2.2426, name: "Place B", id: 2 }
    ]
    render_inline(described_class.new(points: colocated_points))
    expect(page).to have_css('[data-controller="leaflet"]')
    args = JSON.parse(page.find("[data-leaflet-args-value]")["data-leaflet-args-value"])
    expect(args["markers"].length).to eq(1)
    expect(args["markers"].first["anchor"]).to include("Place A")
    expect(args["markers"].first["anchor"]).to include("Place B")
  end

  it "passes compact to the map helper" do
    render_inline(described_class.new(points:, compact: true))
    args = JSON.parse(page.find("[data-leaflet-args-value]")["data-leaflet-args-value"])
    expect(args["styleClass"]).to include("h-(--height-map-compact)")
  end

  it "renders a directory map as a full-height directory region" do
    directory_points = [{ lat: 53.4808, lon: -2.2426, name: "Test Partner", url: "/partners/test-partner" }]

    render_inline(described_class.new(points: directory_points, directory: true))

    expect(page).to have_css("[role='region'][aria-label='#{I18n.t('components.map.directory')}'].h-full")
    args = JSON.parse(page.find("[data-leaflet-args-value]")["data-leaflet-args-value"])
    expect(args["markers"].first["anchor"]).to include("/partners/test-partner", "Test Partner")
  end
end
