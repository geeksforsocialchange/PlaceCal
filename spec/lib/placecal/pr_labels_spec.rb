# frozen_string_literal: true

require "yaml"
require_relative "../../../lib/placecal/pr_labels"

RSpec.describe PlaceCal::PrLabels do
  subject(:rules) { described_class.new(YAML.load_file(File.expand_path("../../../.github/release-drafter.yml", __dir__))) }

  def missing(title: "Group nearby pins", branch: "group-pins", labels: [])
    rules.missing(title:, branch:, labels:)
  end

  it "labels from the branch" do
    expect(missing(branch: "fix/marker-cluster")).to eq(["fix"])
  end

  it "labels from the title, ignoring case" do
    expect(missing(title: "upgrade webmock (6.0.0)")).to eq(["dependencies"])
  end

  it "finds nothing when no rule matches" do
    expect(missing).to be_empty
  end

  it "leaves a PR that already has a release label alone" do
    expect(missing(branch: "fix/marker-cluster", labels: ["security"])).to be_empty
  end

  it "still labels a PR that only has other labels" do
    expect(missing(branch: "fix/marker-cluster", labels: ["good first issue"])).to eq(["fix"])
  end
end
