# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Dormant and ended partners", type: :request do
  let(:site) { create(:site, slug: "test-site") }
  let(:ward) { create(:riverside_ward) }
  let(:partner) { create(:partner, name: "Quiet Group", public_email: "sam@example.org", address: create(:address, neighbourhood: ward)) }
  let!(:event) do
    create(:event, organiser: partner, summary: "Quiet Coffee", address: create(:address, neighbourhood: ward),
                   dtstart: 1.day.from_now, dtend: 1.day.from_now + 1.hour)
  end
  let(:hosts) { ["lvh.me", "#{site.slug}.lvh.me"] }

  before { site.neighbourhoods << ward }

  { "dormant" => [:not_found, "is currently dormant"], "ended" => [:gone, "has ended"] }.each do |status, (code, words)|
    context "when #{status}" do
      before { partner.update!(status:) }

      it "answers links to the partner and its events with a page that only names it" do
        hosts.each do |host|
          [partner_url(partner, host:), event_url(event, host:)].each do |url|
            get url

            expect(response).to have_http_status(code)
            expect(response.parsed_body.at_css("h1").text).to eq("Quiet Group #{words}")
            expect(response.body).not_to include("sam@example.org")
            expect(response.body).not_to include("Quiet Coffee")
          end
        end
      end

      it "answers its feeds and share image with an error" do
        get partner_url(partner, host: "lvh.me", format: :ics)
        expect(response).to have_http_status(code)
        get partner_url(partner, host: "lvh.me", format: :csv)
        expect(response).to have_http_status(code)
        get event_url(event, host: "lvh.me", format: :ics)
        expect(response).to have_http_status(code)
        get "http://lvh.me/partners/#{partner.slug}/opengraph.png"
        expect(response).to have_http_status(:not_found)
      end

      it "leaves the partner and its events out of the listings" do
        hosts.each do |host|
          [partners_url(host:), events_url(host:, period: "future"), events_url(host:, format: :ics)].each do |url|
            get url

            expect(response).to be_successful
            expect(response.body).not_to include("Quiet Group")
            expect(response.body).not_to include("Quiet Coffee")
          end
        end
      end

      it "shows another group's event at its venue without naming or linking to it" do
        other = create(:event, organiser: create(:partner, address: create(:address, neighbourhood: ward)), place: partner, summary: "Visiting Choir",
                               address: create(:address, neighbourhood: ward), dtstart: 2.days.from_now, dtend: 2.days.from_now + 1.hour)

        hosts.each do |host|
          get event_url(other, host:)

          expect(response).to be_successful
          expect(response.body).to include("Visiting Choir")
          expect(response.body).not_to include("Quiet Group")
          expect(response.body).not_to include(partner_path(partner))
        end
      end

      it "keeps another group's event at its venue on a partnership site, at the venue's address" do
        tag = create(:partnership)
        partner.tags << tag
        tagged_site = create(:site, slug: "tagged-site", tags: [tag])
        other = create(:event, organiser: create(:partner), place: partner, address: nil, summary: "Visiting Choir",
                               dtstart: 2.days.from_now, dtend: 2.days.from_now + 1.hour)

        expect(SiteEventsScope.new(site: tagged_site).call).to contain_exactly(other)
        expect(other.resolved_address).to eq(partner.address)
      end

      it "leaves its events out of the homepage's count" do
        expect(DirectoryStatsQuery.new.call[:events]).to eq(0)
      end

      it "leaves the partner out of the news in the public API" do
        create(:article, is_draft: false, published_at: 1.day.ago, partners: [partner])

        post "http://lvh.me/api/v1/graphql", params: { query: "{ articleConnection { nodes { providers { name } } } }" }

        expect(response.parsed_body.dig("data", "articleConnection", "nodes")).to eq([{ "providers" => [] }])
      end

      it "gives nothing away once a moderator hides it too" do
        partner.update!(hidden: true, hidden_reason: "Test", hidden_blame_id: 1)

        get partner_url(partner, host: "lvh.me")

        expect(response).to have_http_status(:not_found)
        expect(response.body).not_to include("Quiet Group")
      end

      it "comes back when it's made active again" do
        partner.update!(status: "active")

        get partner_url(partner, host: "#{site.slug}.lvh.me")

        expect(response).to be_successful
      end
    end
  end
end
