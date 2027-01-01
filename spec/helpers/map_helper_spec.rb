# frozen_string_literal: true

require "rails_helper"

RSpec.describe MapHelper, type: :helper do
  describe "#map_style_url" do
    it "returns pink style for the directory, which has no site" do
      use_current_site(nil)
      expect(helper.send(:map_style_url)).to eq("/map-styles/pink.json")
    end

    it "returns pink style for site with pink theme" do
      use_current_site(create(:site, theme: "pink"))
      expect(helper.send(:map_style_url)).to eq("/map-styles/pink.json")
    end

    it "returns blue style for site with blue theme" do
      use_current_site(create(:site, theme: "blue"))
      expect(helper.send(:map_style_url)).to eq("/map-styles/blue.json")
    end

    it "returns green style for site with green theme" do
      use_current_site(create(:site, theme: "green"))
      expect(helper.send(:map_style_url)).to eq("/map-styles/green.json")
    end

    it "returns orange style for site with orange theme" do
      use_current_site(create(:site, theme: "orange"))
      expect(helper.send(:map_style_url)).to eq("/map-styles/orange.json")
    end

    it "falls back to pink style for a theme that is not registered" do
      use_current_site(build(:site, theme: "nope"))
      expect(helper.send(:map_style_url)).to eq("/map-styles/pink.json")
    end

    it "uses the map style an extension registers", :theme_registry do
      PlaceCal::Extensions.register_theme(:mapped) { |theme| theme.map_style "blue" }
      use_current_site(build(:site, theme: "mapped"))
      expect(helper.send(:map_style_url)).to eq("/map-styles/blue.json")
    end

    it "resolves a map style shipped as an engine asset" do
      use_current_site(build(:site, theme: "example_theme"))
      expect(helper.send(:map_style_url))
        .to match(%r{\A/assets/map-styles/example_theme-[0-9a-f]+\.json\z})
    end
  end

  describe "#center" do
    it "returns false for blank marker data" do
      expect(helper.send(:center, [])).to be false
      expect(helper.send(:center, nil)).to be false
    end

    it "returns single marker position for one marker" do
      markers = [{ position: [53.4668, -2.2339] }]
      expect(helper.send(:center, markers)).to eq([53.4668, -2.2339])
    end

    it "calculates average center for multiple markers" do
      markers = [
        { position: [53.0, -2.0] },
        { position: [54.0, -3.0] }
      ]
      expect(helper.send(:center, markers)).to eq([53.5, -2.5])
    end
  end

  describe "#map_style_class" do
    it "returns the single-point classes for single style mode" do
      result = helper.send(:map_style_class, [], :single, false)
      expect(result).to eq(MapHelper::SINGLE_CLASSES)
    end

    it "returns the multiple-point classes for multi style mode" do
      result = helper.send(:map_style_class, [], :multi, false)
      expect(result).to eq(MapHelper::MULTIPLE_CLASSES)
    end

    it "auto-detects single for one marker" do
      markers = [{ position: [53.0, -2.0] }]
      result = helper.send(:map_style_class, markers, nil, false)
      expect(result).to eq(MapHelper::SINGLE_CLASSES)
    end

    it "auto-detects multiple for several markers" do
      markers = [
        { position: [53.0, -2.0] },
        { position: [54.0, -3.0] }
      ]
      result = helper.send(:map_style_class, markers, nil, false)
      expect(result).to eq(MapHelper::MULTIPLE_CLASSES)
    end

    it "uses the compact height when compact_mode is true" do
      result = helper.send(:map_style_class, [], :single, true)
      expect(result).to include("h-(--height-map-compact)")
    end

    it "keeps the default height when compact_mode is false" do
      result = helper.send(:map_style_class, [], :single, false)
      expect(result).not_to include("h-(--height-map-compact)")
    end

    it "keeps a multiple-point map at full height when compact" do
      result = helper.send(:map_style_class, [], :multi, true)
      expect(result).to eq(MapHelper::MULTIPLE_CLASSES)
    end
  end

  describe "#group_colocated_markers" do
    it "returns markers unchanged when all positions are unique" do
      markers = [
        { position: [53.0, -2.0], anchor: "A" },
        { position: [54.0, -3.0], anchor: "B" }
      ]
      result = helper.send(:group_colocated_markers, markers)
      expect(result.length).to eq(2)
    end

    it "groups markers at the same position into a single marker" do
      markers = [
        { position: [53.0, -2.0], anchor: "Link A".html_safe },
        { position: [53.0, -2.0], anchor: "Link B".html_safe }
      ]
      result = helper.send(:group_colocated_markers, markers)
      expect(result.length).to eq(1)
      expect(result.first[:position]).to eq([53.0, -2.0])
    end

    it "joins the names of markers at the same position" do
      markers = [
        { position: [53.0, -2.0], anchor: "<a>A</a>".html_safe, label: "Place A" },
        { position: [53.0, -2.0], anchor: "<a>B</a>".html_safe, label: "Place B" }
      ]
      result = helper.send(:group_colocated_markers, markers)
      expect(result.first[:label]).to eq("Place A, Place B")
    end

    it "combines anchor HTML with br separators" do
      markers = [
        { position: [53.0, -2.0], anchor: "<a>A</a>".html_safe },
        { position: [53.0, -2.0], anchor: "<a>B</a>".html_safe }
      ]
      result = helper.send(:group_colocated_markers, markers)
      expect(result.first[:anchor]).to include("<a>A</a>")
      expect(result.first[:anchor]).to include("<br")
      expect(result.first[:anchor]).to include("<a>B</a>")
    end

    it "handles markers without anchors" do
      markers = [
        { position: [53.0, -2.0] },
        { position: [53.0, -2.0] }
      ]
      result = helper.send(:group_colocated_markers, markers)
      expect(result.length).to eq(1)
      expect(result.first).not_to have_key(:anchor)
    end

    it "preserves separate groups at different positions" do
      markers = [
        { position: [53.0, -2.0], anchor: "A".html_safe },
        { position: [53.0, -2.0], anchor: "B".html_safe },
        { position: [54.0, -3.0], anchor: "C".html_safe }
      ]
      result = helper.send(:group_colocated_markers, markers)
      expect(result.length).to eq(2)
    end
  end

  describe "#args_for_map" do
    before { use_current_site(create(:site, theme: "pink")) }

    let(:map_points) do
      [
        { lat: 53.4668, lon: -2.2339, name: "Test Partner", id: "test-partner" }
      ]
    end

    it "returns valid JSON" do
      result = helper.args_for_map(map_points, :single, false)
      expect { JSON.parse(result) }.not_to raise_error
    end

    it "includes required keys in output" do
      result = JSON.parse(helper.args_for_map(map_points, :single, false))

      expect(result).to have_key("center")
      expect(result).to have_key("zoom")
      expect(result).to have_key("iconUrl")
      expect(result).to have_key("shadowUrl")
      expect(result).to have_key("markers")
      expect(result).to have_key("styleUrl")
      expect(result).to have_key("styleClass")
    end

    it "includes correct styleUrl for site theme" do
      result = JSON.parse(helper.args_for_map(map_points, :single, false))
      expect(result["styleUrl"]).to eq("/map-styles/pink.json")
    end

    it "includes translated cluster labels" do
      result = JSON.parse(helper.args_for_map(map_points, :single, false))
      expect(result.values_at("clusterOne", "clusterOther"))
        .to eq([I18n.t("components.map.cluster.one"), I18n.t("components.map.cluster.other")])
    end

    it "includes marker positions" do
      result = JSON.parse(helper.args_for_map(map_points, :single, false))
      expect(result["markers"].first["position"]).to eq([53.4668, -2.2339])
    end

    it "groups colocated markers into a single marker" do
      colocated_points = [
        { lat: 53.4668, lon: -2.2339, name: "Partner A", id: "partner-a" },
        { lat: 53.4668, lon: -2.2339, name: "Partner B", id: "partner-b" }
      ]
      result = JSON.parse(helper.args_for_map(colocated_points, nil, false))
      expect(result["markers"].length).to eq(1)
      expect(result["markers"].first["anchor"]).to include("Partner A")
      expect(result["markers"].first["anchor"]).to include("Partner B")
    end

    it "keeps the multiple-point style for colocated markers" do
      colocated_points = [
        { lat: 53.4668, lon: -2.2339, name: "Partner A", id: "partner-a" },
        { lat: 53.4668, lon: -2.2339, name: "Partner B", id: "partner-b" }
      ]
      result = JSON.parse(helper.args_for_map(colocated_points, nil, false))
      expect(result["styleClass"]).to eq(MapHelper::MULTIPLE_CLASSES)
    end

    it "filters out nil map points" do
      points_with_nil = [nil, map_points.first, nil]
      result = JSON.parse(helper.args_for_map(points_with_nil, :single, false))
      expect(result["markers"].length).to eq(1)
    end

    it "uses directory map settings and keeps colocated locations as separate markers" do
      colocated_points = [
        { lat: 53.4668, lon: -2.2339, name: "Partner A", url: "/partners/partner-a" },
        { lat: 53.4668, lon: -2.2339, name: "Partner B", url: "/partners/partner-b" }
      ]

      result = JSON.parse(helper.args_for_map(colocated_points, nil, false, directory_mode: true))

      expect(result["styleUrl"]).to eq("/map-styles/pink.json")
      expect(result["styleClass"]).to eq([])
      expect(result["markers"].length).to eq(2)
      expect(result["markers"].map { it["label"] }).to eq(["Partner A", "Partner B"])
      expect(result["markers"][0]["anchor"]).to include("/partners/partner-a", "Partner A")
      expect(result["markers"][1]["anchor"]).to include("/partners/partner-b", "Partner B")
    end

    it "keeps normal map marker grouping when directory mode is off" do
      colocated_points = [
        { lat: 53.4668, lon: -2.2339, name: "Partner A", url: "/partners/partner-a" },
        { lat: 53.4668, lon: -2.2339, name: "Partner B", url: "/partners/partner-b" }
      ]

      result = JSON.parse(helper.args_for_map(colocated_points, nil, false))

      expect(result["markers"].length).to eq(1)
      expect(result["markers"].first["anchor"]).to be_nil
    end
  end
end
