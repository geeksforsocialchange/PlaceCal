# frozen_string_literal: true

require "rails_helper"

RSpec.describe "GraphQL Partners", type: :request do
  def execute_query(query_string, variables: {})
    post "/api/v1/graphql", params: { query: query_string, variables: variables.to_json }
    response.parsed_body
  end

  describe "partnerConnection query" do
    let!(:partners) { create_list(:partner, 5) }

    let(:query) do
      <<-GRAPHQL
        query {
          partnerConnection {
            edges {
              node {
                id
                name
                summary
                description
              }
            }
          }
        }
      GRAPHQL
    end

    it "returns partners with pagination" do
      result = execute_query(query)

      expect(result["errors"]).to be_nil
      expect(result["data"]["partnerConnection"]["edges"].length).to eq(5)
    end

    it "includes partner details" do
      result = execute_query(query)

      edges = result["data"]["partnerConnection"]["edges"]
      partners.each do |partner|
        node = edges.find { |e| e["node"]["id"] == partner.id.to_s }&.dig("node")
        expect(node).to be_present, "Expected to find partner #{partner.id} in response"
        expect(node["name"]).to eq(partner.name)
        expect(node["summary"]).to eq(partner.summary)
      end
    end
  end

  describe "partner query" do
    let(:partner) { create(:riverside_partner) }

    let(:query) do
      <<-GRAPHQL
        query($id: ID!) {
          partner(id: $id) {
            id
            name
            summary
            description
            url
            address {
              streetAddress
              postalCode
              addressLocality
              neighbourhood {
                name
                abbreviatedName
                unit
              }
            }
          }
        }
      GRAPHQL
    end

    it "returns a specific partner by ID" do
      result = execute_query(query, variables: { id: partner.id })

      expect(result["errors"]).to be_nil
      expect(result["data"]["partner"]["id"]).to eq(partner.id.to_s)
      expect(result["data"]["partner"]["name"]).to eq(partner.name)
    end

    it "includes address with neighbourhood" do
      result = execute_query(query, variables: { id: partner.id })

      address_data = result["data"]["partner"]["address"]
      expect(address_data["postalCode"]).to eq(partner.address.postcode)
      expect(address_data["neighbourhood"]).to be_present
      expect(address_data["neighbourhood"]["name"]).to eq("Riverside")
    end

    it "returns error for non-existent partner" do
      result = execute_query(query, variables: { id: 999_999 })

      # GraphQL returns error when record not found
      expect(result["errors"]).to be_present
    end

    it "returns a null locality when the address has no neighbourhood" do
      partner.address.update_columns(neighbourhood_id: nil) # rubocop:disable Rails/SkipsModelValidations -- legacy data saves would now reject
      result = execute_query(query, variables: { id: partner.id })

      expect(result["errors"]).to be_nil
      expect(result["data"]["partner"]["address"]["addressLocality"]).to be_nil
    end

    it "returns null opening hours when they are blank or not JSON" do
      hours_query = "query($id: ID!) { partner(id: $id) { openingHours { dayOfWeek } } }"
      ["", "not json"].each do |stored|
        partner.update_columns(opening_times: stored) # rubocop:disable Rails/SkipsModelValidations -- legacy data saves would now reject
        result = execute_query(hours_query, variables: { id: partner.id })

        expect(result["errors"]).to be_nil
        expect(result["data"]["partner"]["openingHours"]).to be_nil
      end
    end
  end

  describe "partner social link fields" do
    let(:partner) do
      create(:riverside_partner, social_links: ["https://social.coop/@rch", "https://www.facebook.com/groups/rch",
                                                "https://twitter.com/rch", "https://www.instagram.com/rch/",
                                                "https://x.com/rch_new"])
    end
    let(:query) do
      <<-GRAPHQL
        query($id: ID!) {
          partner(id: $id) {
            twitterUrl
            facebookUrl
            instagramUrl
            socialLinks { url platform name handle }
          }
        }
      GRAPHQL
    end

    it "lists every link with its recognised platform, name and handle" do
      result = execute_query(query, variables: { id: partner.id })

      expect(result["errors"]).to be_nil
      expect(result["data"]["partner"]["socialLinks"]).to eq(
        [
          { "url" => "https://social.coop/@rch", "platform" => "mastodon", "name" => "Mastodon", "handle" => "@rch@social.coop" },
          { "url" => "https://www.facebook.com/groups/rch", "platform" => "facebook", "name" => "Facebook", "handle" => nil },
          { "url" => "https://twitter.com/rch", "platform" => "x", "name" => "X", "handle" => "@rch" },
          { "url" => "https://www.instagram.com/rch/", "platform" => "instagram", "name" => "Instagram", "handle" => "@rch" },
          { "url" => "https://x.com/rch_new", "platform" => "x", "name" => "X", "handle" => "@rch_new" }
        ]
      )
    end

    it "keeps the single-network URL fields, as full URLs from the first link on each network" do
      result = execute_query(query, variables: { id: partner.id })

      expect(result["data"]["partner"]).to include(
        "twitterUrl" => "https://twitter.com/rch",
        "facebookUrl" => "https://www.facebook.com/groups/rch",
        "instagramUrl" => "https://www.instagram.com/rch/"
      )
    end

    it "returns an empty list and null URLs for a partner with no links" do
      partner.update!(social_links: [])
      result = execute_query(query, variables: { id: partner.id })

      expect(result["data"]["partner"]).to eq(
        "twitterUrl" => nil, "facebookUrl" => nil, "instagramUrl" => nil, "socialLinks" => []
      )
    end
  end

  describe "partner events field" do
    let(:partner) { create(:partner) }
    let!(:future_event) { create(:event, organiser: partner, dtstart: 1.week.from_now, dtend: 1.week.from_now + 2.hours) }
    let!(:recurring_event) do
      create(:event, organiser: partner, dtstart: 1.week.from_now, dtend: 1.week.from_now + 2.hours,
                     rrule: [{ "table" => { "frequency" => "weekly" } }])
    end
    let!(:past_event) { create(:past_event, organiser: partner) }
    let!(:other_partner_event) { create(:event) }

    let(:query) do
      <<-GRAPHQL
        query($id: ID!) {
          partner(id: $id) {
            id
            events {
              id
              name
              startDate
              endDate
              repeatFrequency
            }
          }
        }
      GRAPHQL
    end

    it "returns only upcoming events for the partner" do
      result = execute_query(query, variables: { id: partner.id })

      expect(result["errors"]).to be_nil
      events = result["data"]["partner"]["events"]
      event_ids = events.map { |e| e["id"].to_i }

      expect(event_ids).to include(future_event.id)
      expect(event_ids).not_to include(past_event.id)
      expect(event_ids).not_to include(other_partner_event.id)
    end

    it "includes repeat frequency for recurring events" do
      result = execute_query(query, variables: { id: partner.id })

      events = result["data"]["partner"]["events"]
      recurring = events.find { |e| e["id"].to_i == recurring_event.id }
      one_off = events.find { |e| e["id"].to_i == future_event.id }

      expect(recurring["repeatFrequency"]).to eq("Weekly")
      expect(one_off["repeatFrequency"]).to be_nil
    end

    it "returns at most the documented number of events, soonest first" do
      stub_const("Types::PartnerType::LIST_LIMIT", 2)
      create(:event, organiser: partner, dtstart: 1.day.from_now)
      create(:event, organiser: partner, dtstart: 2.weeks.from_now)

      events = execute_query(query, variables: { id: partner.id })["data"]["partner"]["events"]

      expect(events.pluck("startDate")).to eq([1.day.from_now, 1.week.from_now].map(&:iso8601))
    end
  end

  describe "partner articles field" do
    let(:partner) { create(:partner) }
    let(:query) do
      <<-GRAPHQL
        query($id: ID!) {
          partner(id: $id) {
            articles { headline }
          }
        }
      GRAPHQL
    end

    it "returns at most the documented number of published articles, newest first" do
      stub_const("Types::PartnerType::LIST_LIMIT", 2)
      { "Old" => 3.days.ago, "Newer" => 2.days.ago, "Newest" => 1.day.ago }.each do |title, published_at|
        create(:article, title:, published_at:, partners: [partner])
      end
      create(:draft_article, title: "Draft", partners: [partner])
      create(:article, title: "Other partner's", published_at: Time.current, partners: [create(:partner)])

      articles = execute_query(query, variables: { id: partner.id })["data"]["partner"]["articles"]

      expect(articles.pluck("headline")).to eq(%w[Newest Newer])
    end
  end

  describe "partnersByTag query" do
    let(:category) { create(:category_tag) }
    let!(:tagged_partners) do
      create_list(:partner, 3).each { |p| p.tags << category }
    end
    let!(:untagged_partner) { create(:partner) }

    let(:query) do
      <<-GRAPHQL
        query($tagId: ID!) {
          partnersByTag(tagId: $tagId) {
            id
            name
          }
        }
      GRAPHQL
    end

    it "returns only partners with the specified tag" do
      result = execute_query(query, variables: { tagId: category.id })

      expect(result["errors"]).to be_nil
      partner_ids = result["data"]["partnersByTag"].map { |p| p["id"].to_i }

      tagged_partners.each do |partner|
        expect(partner_ids).to include(partner.id)
      end
      expect(partner_ids).not_to include(untagged_partner.id)
    end

    it "returns at most the documented number of partners" do
      stub_const("Types::TAG_LIST_LIMIT", 2)

      result = execute_query(query, variables: { tagId: category.id })

      expect(result["data"]["partnersByTag"].length).to eq(2)
    end

    it "states the maximum in the field description" do
      expect(PlaceCalSchema.query.get_field("partnersByTag").description).to include("at most 1000 partners")
    end
  end
end
