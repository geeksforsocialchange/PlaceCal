# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Public Sitemaps", type: :request do
  let!(:local_site) do
    create(:site, slug: "mossley", is_published: true,
                  contact_email: "hello@mossley.example.org")
  end

  # A sitemap belongs to a site or to the directory, and the admin subdomain is
  # neither. The router bounces it to the apex before the controller sees it;
  # SitemapsController#require_site_or_directory is the controller saying the
  # same thing for itself, so #base_url's fallback to the directory URL can
  # never serve the nationwide sitemap under some other host.
  describe "on the admin subdomain" do
    it "never serves a sitemap" do
      get "/sitemap.xml", headers: { "Host" => "admin.lvh.me" }

      expect(response.body).not_to include("sitemapindex")
      expect(response).to have_http_status(:moved_permanently)
    end

    it "404s when the request reaches the controller anyway" do
      allow_any_instance_of(SitemapsController).to receive(:directory_request?).and_return(false)

      get "/sitemap.xml", headers: { "Host" => "lvh.me" }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "on the apex (directory)" do
    let(:host) { "lvh.me" }

    describe "GET /sitemap.xml" do
      it "returns a sitemap index with sub-sitemaps" do
        get "/sitemap.xml", headers: { "Host" => host }
        expect(response).to be_successful
        expect(response.content_type).to include("xml")
        expect(response.body).to include("sitemapindex")
        %w[partners events partnerships pages].each do |section|
          expect(response.body).to include("https://placecal.org/sitemap/#{section}.xml")
        end
      end
    end

    describe "GET /sitemap/partners.xml" do
      let!(:partner) { create(:partner, slug: "test-partner") }

      it "includes visible partners" do
        get "/sitemap/partners.xml", headers: { "Host" => host }
        expect(response).to be_successful
        expect(response.body).to include("https://placecal.org/partners/test-partner")
      end

      it "excludes hidden partners" do
        admin = create(:root)
        partner.update!(hidden: true, hidden_reason: "test", hidden_blame_id: admin.id)
        get "/sitemap/partners.xml", headers: { "Host" => host }
        expect(response.body).not_to include("test-partner")
      end
    end

    describe "GET /sitemap/events.xml" do
      let!(:upcoming_event) { create(:event, dtstart: 1.week.from_now, dtend: 1.week.from_now + 1.hour) }
      let!(:past_event) { create(:event, dtstart: 1.week.ago, dtend: 1.week.ago + 1.hour) }
      let!(:ongoing_event) { create(:event, dtstart: 1.day.ago, dtend: 1.day.from_now) }
      let!(:far_future_event) { create(:event, dtstart: 6.months.from_now, dtend: 6.months.from_now + 1.hour) }

      it "includes upcoming events" do
        get "/sitemap/events.xml", headers: { "Host" => host }
        expect(response).to be_successful
        expect(response.body).to include("https://placecal.org/events/#{upcoming_event.to_param}")
      end

      # Past event pages are noindexed (see Views::Events::Show), so listing
      # them would trigger "submitted URL marked noindex" warnings.
      it "excludes past events" do
        get "/sitemap/events.xml", headers: { "Host" => host }
        expect(response.body).not_to include("events/#{past_event.to_param}")
      end

      it "includes multi-day events still running" do
        get "/sitemap/events.xml", headers: { "Host" => host }
        expect(response.body).to include("events/#{ongoing_event.to_param}")
      end

      # Far-off events aren't linked from the listings, so they'd be orphan pages.
      it "excludes events beyond the sitemap window" do
        get "/sitemap/events.xml", headers: { "Host" => host }
        expect(response.body).not_to include("events/#{far_future_event.to_param}")
      end

      it "excludes events from hidden organisers" do
        admin = create(:root)
        upcoming_event.organiser.update!(hidden: true, hidden_reason: "test", hidden_blame_id: admin.id)

        get "/sitemap/events.xml", headers: { "Host" => host }
        expect(response.body).not_to include("events/#{upcoming_event.id}")
      end
    end

    describe "GET /sitemap/partnerships.xml" do
      it "includes partnerships index and published sites" do
        get "/sitemap/partnerships.xml", headers: { "Host" => host }
        expect(response).to be_successful
        expect(response.body).to include("https://placecal.org/partnerships")
        expect(response.body).to include("https://placecal.org/partnerships/mossley")
        expect(response.body).to include("https://mossley.placecal.org")
      end

      it "lists each site at its canonical URL: a served domain, else its subdomain" do
        serve_hosts("placecal.org", "*.placecal.org", "transdimension.uk")
        create(:site, slug: "trans-dimension", domain: "transdimension.uk", is_published: true)
        create(:site, slug: "fruitsaladevents", domain: "fruitsaladevents.co.uk", is_published: true)

        get "/sitemap/partnerships.xml", headers: { "Host" => host }
        expect(response.body).to include("<loc>https://transdimension.uk</loc>")
        expect(response.body).to include("<loc>https://fruitsaladevents.placecal.org</loc>")
        expect(response.body).not_to include("fruitsaladevents.co.uk")
      end
    end

    describe "GET /sitemap/pages.xml" do
      it "leaves out news, which the directory doesn't serve" do
        create(:article, slug: "directory-news", is_draft: false)

        get "/sitemap/pages.xml", headers: { "Host" => host }

        expect(response.body).not_to include("/news/")
      end

      it "includes static pages" do
        get "/sitemap/pages.xml", headers: { "Host" => host }
        expect(response).to be_successful
        expect(response.body).to include("https://placecal.org")
        expect(response.body).to include("https://placecal.org/partners")
        expect(response.body).to include("https://placecal.org/events")
        expect(response.body).to include("https://placecal.org/privacy")
        expect(response.body).to include("https://placecal.org/sustainability")
        expect(response.body).to include("https://placecal.org/accessibility")
        expect(response.body).not_to include("find-placecal")
      end
    end
  end

  describe "on a local site" do
    let(:host) { "mossley.lvh.me" }

    let!(:site_neighbourhood) { create(:neighbourhood) }
    let!(:other_neighbourhood) { create(:neighbourhood) }

    let!(:site_partner) do
      create(:partner, slug: "site-partner", address: create(:address, neighbourhood: site_neighbourhood))
    end
    let!(:other_partner) do
      create(:partner, slug: "other-site-partner", address: create(:address, neighbourhood: other_neighbourhood))
    end

    let!(:site_event) do
      create(:event, organiser: site_partner, dtstart: 1.week.from_now, dtend: 1.week.from_now + 1.hour)
    end
    let!(:other_event) do
      create(:event, organiser: other_partner, dtstart: 1.week.from_now, dtend: 1.week.from_now + 1.hour)
    end

    let!(:site_article) do
      article = create(:article, slug: "site-news", is_draft: false)
      create(:article_partner, article:, partner: site_partner)
      article
    end

    before do
      create(:sites_neighbourhood, site: local_site, neighbourhood: site_neighbourhood)
      create(:site, slug: "other", is_published: true).tap do |other|
        create(:sites_neighbourhood, site: other, neighbourhood: other_neighbourhood)
      end
    end

    describe "GET /sitemap.xml" do
      it "lists only its pages, as its partners and events are canonical on the directory" do
        get "/sitemap.xml", headers: { "Host" => host }
        expect(response).to be_successful
        expect(response.content_type).to include("xml")
        expect(response.body).to include("https://mossley.placecal.org/sitemap/pages.xml")
        expect(response.body).not_to include("sitemap/partners.xml", "sitemap/events.xml")
      end

      it "does not advertise the directory or the partnerships section" do
        get "/sitemap.xml", headers: { "Host" => host }
        expect(response.body).not_to include("https://placecal.org/")
        expect(response.body).not_to include("partnerships")
      end

      it "varies on Host, since the same path serves a different sitemap per site" do
        get "/sitemap.xml", headers: { "Host" => host }

        expect(response.headers["Cache-Control"]).to include("public")
        expect(response.headers["Vary"]).to include("Host")
      end
    end

    describe "GET /sitemap/partners.xml" do
      it "is empty, as the directory's sitemap lists them" do
        get "/sitemap/partners.xml", headers: { "Host" => host }
        expect(response).to be_successful
        expect(response.body).not_to include("<url>")
      end
    end

    describe "GET /sitemap/events.xml" do
      it "is empty, as the directory's sitemap lists them" do
        get "/sitemap/events.xml", headers: { "Host" => host }
        expect(response).to be_successful
        expect(response.body).not_to include("<url>")
      end
    end

    context "with a domain this deploy doesn't serve" do
      before { local_site.update!(domain: "mossley.example.org") }

      it "treats the site as being on its subdomain" do
        get "/sitemap/partners.xml", headers: { "Host" => host }
        expect(response.body).not_to include("<url>")
      end
    end

    context "when served on its own domain" do
      let(:host) { "mossley.example.org" }

      before do
        serve_hosts("lvh.me", "*.lvh.me", host)
        local_site.update!(domain: host)
      end

      it "lists its partners and events sections too" do
        get "/sitemap.xml", headers: { "Host" => host }
        %w[partners events pages].each do |section|
          expect(response.body).to include("https://mossley.example.org/sitemap/#{section}.xml")
        end
      end

      it "includes the site's partners with a lastmod" do
        get "/sitemap/partners.xml", headers: { "Host" => host }
        expect(response).to be_successful
        expect(response.body).to include("https://mossley.example.org/partners/site-partner")
        expect(response.body).to match(%r{<lastmod>\d{4}-\d{2}-\d{2}</lastmod>})
      end

      it "excludes partners belonging to another site" do
        get "/sitemap/partners.xml", headers: { "Host" => host }
        expect(response.body).not_to include("other-site-partner")
      end

      it "includes the site's upcoming events" do
        get "/sitemap/events.xml", headers: { "Host" => host }
        expect(response).to be_successful
        expect(response.body).to include("https://mossley.example.org/events/#{site_event.to_param}")
      end

      it "excludes events belonging to another site" do
        get "/sitemap/events.xml", headers: { "Host" => host }
        expect(response.body).not_to include("events/#{other_event.to_param}")
      end
    end

    describe "GET /sitemap/pages.xml" do
      it "includes the site's static pages and news" do
        get "/sitemap/pages.xml", headers: { "Host" => host }
        expect(response).to be_successful
        expect(response.body).to include("<loc>https://mossley.placecal.org</loc>")
        expect(response.body).to include("https://mossley.placecal.org/partners")
        expect(response.body).to include("https://mossley.placecal.org/events")
        expect(response.body).to include("https://mossley.placecal.org/privacy")
        expect(response.body).to include("https://mossley.placecal.org/get-in-touch")
        expect(response.body).to include("https://mossley.placecal.org/news/site-news")
      end

      it "does not link to the directory" do
        get "/sitemap/pages.xml", headers: { "Host" => host }
        expect(response.body).not_to include("https://placecal.org/")
      end

      it "lists /privacy once" do
        get "/sitemap/pages.xml", headers: { "Host" => host }

        expect(response.body.scan("<loc>https://mossley.placecal.org/privacy</loc>").size).to eq(1)
      end

      # Mirrors SiteNavigation#join_navigation: no enquiries address, no Join.
      it "omits /get-in-touch for a site that takes no enquiries" do
        local_site.update!(contact_email: nil)

        get "/sitemap/pages.xml", headers: { "Host" => host }

        expect(response.body).not_to include("https://mossley.placecal.org/get-in-touch")
      end

      # The other half of that method: a theme whose own footer carries the
      # link turns the nav one off, and the sitemap should not advertise a page
      # the site does not link to either.
      it "omits /get-in-touch for a theme that opts out of the nav Join link", :theme_registry do
        PlaceCal::Extensions.register_theme(:no_join_sitemap_theme) { |theme| theme.nav_join false }
        local_site.update!(theme: "no_join_sitemap_theme")

        get "/sitemap/pages.xml", headers: { "Host" => host }

        expect(response).to be_successful
        expect(response.body).not_to include("https://mossley.placecal.org/get-in-touch")
        expect(response.body).to include("https://mossley.placecal.org/privacy")
      end
    end

    describe "GET /sitemap/partnerships.xml" do
      it "is empty (partnerships are a directory concept)" do
        get "/sitemap/partnerships.xml", headers: { "Host" => host }
        expect(response).to be_successful
        expect(response.body).not_to include("<url>")
      end
    end
  end

  describe "robots.txt" do
    it "advertises the site's own sitemap for published sites" do
      get "/robots.txt", headers: { "Host" => "mossley.lvh.me" }
      expect(response.body).to include("Sitemap: https://mossley.placecal.org/sitemap.xml")
      expect(response.body).not_to include("Sitemap: https://placecal.org/sitemap.xml")
    end

    it "serves a crawlable robots.txt with sitemap on the apex" do
      get "/robots.txt", headers: { "Host" => "lvh.me" }
      expect(response.body).to include("Sitemap: https://placecal.org/sitemap.xml")
      expect(response.body).not_to include("Disallow: /\n")
    end

    it "disallows everything on the admin subdomain" do
      get "/robots.txt", headers: { "Host" => "admin.lvh.me" }
      expect(response.body).to include("Disallow: /")
    end
  end
end
