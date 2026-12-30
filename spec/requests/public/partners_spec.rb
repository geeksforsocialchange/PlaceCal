# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Public Partners", type: :request do
  let(:site) { create(:site, slug: "test-site") }
  let(:ward) { create(:riverside_ward) }

  before do
    site.neighbourhoods << ward
  end

  def page_actions_links
    Capybara.string(response.body).find("nav[aria-label='#{I18n.t('page_actions.label')}']").all("a")
  end

  describe "GET /partners" do
    # Must use same ward instance - :riverside_address creates NEW ward via association
    let!(:partners) do
      Array.new(3) do
        address = create(:address, neighbourhood: ward)
        create(:partner, address:)
      end
    end

    it "returns successful response" do
      get partners_url(host: "#{site.slug}.lvh.me")
      expect(response).to be_successful
    end

    it "displays partners in site neighbourhood" do
      get partners_url(host: "#{site.slug}.lvh.me")
      partners.each do |partner|
        expect(response.body).to include(partner.name)
      end
    end

    it "does not show hidden partners" do
      hidden_partner = create(:partner,
                              address: create(:address, neighbourhood: ward),
                              hidden: true,
                              hidden_reason: "Test",
                              hidden_blame_id: 1)
      get partners_url(host: "#{site.slug}.lvh.me")
      expect(response.body).not_to include(hidden_partner.name)
    end

    it "shows the empty-state message in place of the list when the search matches nothing" do
      get partners_url(host: "#{site.slug}.lvh.me", params: { q: "zzzz-no-such-partner" })

      expect(response.body).to include(I18n.t("partners.index.empty"))
      expect(response.parsed_body.at_css("#partners")).to be_nil
    end

    it "does not show the empty-state message when partners match" do
      get partners_url(host: "#{site.slug}.lvh.me")

      expect(response.body).not_to include(I18n.t("partners.index.empty"))
    end
  end

  describe "GET /partners/:id" do
    let(:partner) { create(:riverside_partner, address: create(:riverside_address, neighbourhood: ward)) }

    it "shows the partner details" do
      get partner_url(partner, host: "#{site.slug}.lvh.me")
      expect(response).to be_successful
      expect(response.body).to include(partner.name)
    end

    it "names social accounts by handle on a built-in theme" do
      partner.update!(social_links: ["https://social.coop/@riverside_hub"])
      get partner_url(partner, host: "#{site.slug}.lvh.me")
      expect(response.body).to include(">@riverside_hub@social.coop<span class=\"sr-only\"> on Mastodon</span></a>")
    end

    it "canonicalises to the directory apex, not the site subdomain" do
      get partner_url(partner, host: "#{site.slug}.lvh.me")
      expect(response.body).to include(
        %(<link rel="canonical" href="https://placecal.org/partners/#{partner.slug}">)
      )
    end

    it "emits JSON-LD whose @id matches the canonical" do
      get partner_url(partner, host: "#{site.slug}.lvh.me")
      expect(response.body).to include(
        %("@id":"https://placecal.org/partners/#{partner.slug}")
      )
    end

    context "when the site is served on its own domain" do
      let(:site) { create(:site, slug: "trans-dimension", domain: "transdimension.uk") }

      before { serve_hosts("transdimension.uk") }

      it "canonicalises to the domain, with a JSON-LD @id and permalink to match" do
        get partner_url(partner, host: "transdimension.uk")
        permalink = Nokogiri::HTML(response.body).css("[data-scope='meta'] a").find { it.text == I18n.t("components.meta.permalink") }
        expect(permalink["href"]).to eq("https://transdimension.uk/partners/#{partner.slug}")
        expect(response.body).to include(
          %(<link rel="canonical" href="https://transdimension.uk/partners/#{partner.slug}">),
          %(<meta property="og:url" content="https://transdimension.uk/partners/#{partner.slug}">),
          %("@id":"https://transdimension.uk/partners/#{partner.slug}")
        )
      end
    end

    it "301-redirects the numeric URL to the slug, keeping its query and format" do
      get "http://#{site.slug}.lvh.me/partners/#{partner.id}.ics?period=week"
      expect(response).to have_http_status(:moved_permanently)
      expect(response).to redirect_to("http://#{site.slug}.lvh.me/partners/#{partner.slug}.ics?period=week")
    end

    it "keeps the date when redirecting a numeric URL" do
      get "http://#{site.slug}.lvh.me/partners/#{partner.id}/events/2026/11/6"
      expect(response).to redirect_to("http://#{site.slug}.lvh.me/partners/#{partner.slug}/events/2026/11/6")
    end

    it "treats the query as data when redirecting a numeric URL" do
      get "http://#{site.slug}.lvh.me/partners/#{partner.id}?host=evil.example&only_path=false"
      expect(URI(response.location).host).to eq("#{site.slug}.lvh.me")
    end

    it "links the permalink to the slug URL" do
      get partner_url(partner, host: "#{site.slug}.lvh.me")
      link = Nokogiri::HTML(response.body).css("[data-scope='meta'] a").find { it.text == I18n.t("components.meta.permalink") }
      expect(link["href"]).to eq("https://placecal.org/partners/#{partner.slug}")
    end

    it "keeps feeds out of search results, but not the page" do
      get partner_url(partner, host: "#{site.slug}.lvh.me", format: :csv)
      expect(response.headers["X-Robots-Tag"]).to eq("noindex")

      get partner_url(partner, host: "#{site.slug}.lvh.me")
      expect(response.headers["X-Robots-Tag"]).to be_nil
    end

    it "keeps the page indexable for crawlers that accept anything" do
      get partner_url(partner, host: "#{site.slug}.lvh.me"), headers: { "Accept" => "*/*" }
      expect(response.media_type).to eq("text/html")
      expect(response.headers["X-Robots-Tag"]).to be_nil
    end

    it "fills the description out from the partner's description" do
      partner.update!(summary: "A short summary", description: "A longer description of the group.")
      get partner_url(partner, host: "#{site.slug}.lvh.me")
      expect(response.body).to include(
        %(<meta name="description" content="A short summary. A longer description of the group.">)
      )
    end

    it "shows partner summary" do
      get partner_url(partner, host: "#{site.slug}.lvh.me")
      expect(response.body).to include(partner.summary)
    end

    it "shows partner address" do
      get partner_url(partner, host: "#{site.slug}.lvh.me")
      expect(response.body).to include(partner.address.postcode)
    end

    it "shows the page title with locality" do
      named_partner = create(:partner, name: "Tea Dance Collective", address: create(:address, neighbourhood: ward))
      get partner_url(named_partner, host: "#{site.slug}.lvh.me")
      expect(response.body).to include(
        "<title>Tea Dance Collective, #{ward.name} | #{site.name}</title>"
      )
    end

    it "omits the locality when the partner name already contains it" do
      # riverside_partner is "Riverside Community Hub" in the Riverside ward
      get partner_url(partner, host: "#{site.slug}.lvh.me")
      expect(response.body).to include("<title>#{partner.name} | #{site.name}</title>")
    end

    it "leaves the way back to the index to the breadcrumb, with no hero back link" do
      get partner_url(partner, host: "#{site.slug}.lvh.me")

      expect(Capybara.string(response.body)).not_to have_css("[data-scope='hero'][data-part='root'] a[href='#{partners_path}']")
    end

    it "lists the feed and the permalink in the meta band on a core theme" do
      get partner_url(partner, host: "#{site.slug}.lvh.me")

      links = page_actions_links
      expect(links.map(&:text)).to eq([I18n.t("partners.show.subscribe_ical", name: partner.name), I18n.t("components.meta.permalink")])
      expect(links.first[:href]).to start_with("webcal://").and include(".ics")
    end

    it "includes Organization JSON-LD structured data" do
      get partner_url(partner, host: "#{site.slug}.lvh.me")
      json_ld_blocks = response.body.scan(%r{<script type="application/ld\+json">(.+?)</script>}m)
      org_ld = json_ld_blocks.map { |m| JSON.parse(m[0]) }.find { |d| d["@type"] == "Organization" }

      expect(org_ld).to be_present
      expect(org_ld["name"]).to eq(partner.name)
    end

    it "includes site-level WebSite JSON-LD" do
      get partner_url(partner, host: "#{site.slug}.lvh.me")
      json_ld_blocks = response.body.scan(%r{<script type="application/ld\+json">(.+?)</script>}m)
      website_ld = json_ld_blocks.map { |m| JSON.parse(m[0]) }.find { |d| d["@type"] == "WebSite" }

      expect(website_ld).to be_present
    end

    context "without accessibility info" do
      it "hides accessibility section" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")
        expect(response.body).not_to include("accessibility-info")
      end
    end

    context "with accessibility info" do
      let(:sidebar) { Capybara.string(response.body).find("aside") }
      let(:sidebar_headings) { sidebar.all("h2").map(&:text) }

      before { partner.update!(accessibility_info: "Wheelchair accessible entrance") }

      it "shows the accessibility text in a collapsible under its sidebar heading" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")
        details = sidebar.find("h2", text: I18n.t("partners.show.accessibility_heading")).find(:xpath, "following-sibling::*[1]")

        expect(details.tag_name).to eq("details")
        expect(details).to have_css("summary", text: I18n.t("partners.show.accessibility_summary"))
        expect(details).to have_text("Wheelchair accessible entrance")
        expect(response.body.scan("Wheelchair accessible entrance").size).to eq(1)
      end

      it "places the accessibility section after the opening times" do
        partner.update!(opening_times: [{ dayOfWeek: "http://schema.org/Monday",
                                          opens: "09:00:00", closes: "17:00:00" }].to_json)
        get partner_url(partner, host: "#{site.slug}.lvh.me")

        expect(sidebar_headings).to eq([I18n.t("partners.show.opening_times_heading"),
                                        I18n.t("partners.show.accessibility_heading")])
      end

      it "shows the accessibility section when there are no opening times" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")

        expect(sidebar_headings).to eq([I18n.t("partners.show.accessibility_heading")])
      end
    end

    context "with a service area and no address" do
      let(:area_partner) do
        partner = build(:partner, address: nil)
        partner.service_areas.build(neighbourhood: ward)
        partner.tap(&:save!)
      end

      it "puts the service area under the Address heading with no empty postal address" do
        get partner_url(area_partner, host: "#{site.slug}.lvh.me")
        page = Capybara.string(response.body)
        heading = page.find("h2", text: I18n.t("partners.show.address_heading"))

        expect(heading.find(:xpath, "following-sibling::*[1]")).to have_text(ward.name)
        expect(page).to have_no_css("[typeof='PostalAddress']")
      end
    end

    context "without calendar" do
      it "shows no events message" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")
        expect(response.body).to include("does not list events")
      end
    end
  end

  describe "GET /partners/:id opening times" do
    let(:partner) { create(:riverside_partner, address: create(:riverside_address, neighbourhood: ward)) }
    let(:page) { Capybara.string(response.body) }

    { "site" => "test-site.lvh.me", "directory" => "lvh.me" }.each do |label, host|
      it "shows each opening time on the #{label} partner page" do
        partner.update!(opening_times: [{ dayOfWeek: "http://schema.org/Monday", opens: "09:00:00", closes: "17:00:00" }].to_json)
        get partner_url(partner, host:)

        expect(page).to have_css("li", text: "Monday 9:00am \u2013 5:00pm", normalize_ws: true)
      end

      it "shows markup in a stored day name as text on the #{label} partner page" do
        stored = [{ dayOfWeek: '<b id="probe">Mon', opens: "09:00:00", closes: "17:00:00" }].to_json
        partner.update_columns(opening_times: stored) # rubocop:disable Rails/SkipsModelValidations -- simulates a value stored before validation
        get partner_url(partner, host:)

        expect(page).to have_no_css("b#probe")
        expect(page).to have_text('<b id="probe">Mon')
        expect(response.body).not_to include('<b id="probe"')
      end
    end
  end

  describe "GET /partners/:id for a partner not on this site" do
    # A separate ward the site does not own — the partner is real but
    # belongs to a different part of the country (issue #1722).
    let(:offsite_partner) do
      create(:partner, address: create(:address, neighbourhood: create(:oldtown_ward)))
    end

    it "301-redirects to the canonical directory URL" do
      get partner_url(offsite_partner, host: "#{site.slug}.lvh.me")
      expect(response).to redirect_to("https://placecal.org/partners/#{offsite_partner.slug}")
      expect(response).to have_http_status(:moved_permanently)
    end

    it "still renders on the directory apex" do
      get partner_url(offsite_partner, host: "lvh.me")
      expect(response).to be_successful
    end

    it "preserves the format so ics feed subscriptions keep working" do
      get partner_url(offsite_partner, host: "#{site.slug}.lvh.me", format: :ics)
      expect(response).to redirect_to("https://placecal.org/partners/#{offsite_partner.slug}.ics")
    end

    it "renders when the partner has a service area in the site" do
      offsite_partner.service_areas.create!(neighbourhood: ward)
      get partner_url(offsite_partner, host: "#{site.slug}.lvh.me")
      expect(response).to be_successful
    end
  end

  describe "GET /partners with category filter" do
    let(:category) { create(:category_tag) }
    # Must use same ward instance
    let!(:categorized_partner) do
      partner = create(:partner, address: create(:address, neighbourhood: ward))
      partner.categories << category
      partner
    end
    let!(:uncategorized_partner) do
      create(:partner, address: create(:address, neighbourhood: ward))
    end

    it "filters partners by category" do
      # Filter by category ID since slug format may vary
      get partners_url(host: "#{site.slug}.lvh.me", params: { category: category.id })
      expect(response).to be_successful
    end
  end

  describe "GET /partners with neighbourhood filter" do
    # Must use same ward instance
    let!(:riverside_partner) do
      create(:partner, address: create(:address, neighbourhood: ward))
    end

    it "filters partners by neighbourhood" do
      # Controller expects neighbourhood ID, not name
      get partners_url(host: "#{site.slug}.lvh.me", params: { neighbourhood: ward.id })
      expect(response).to be_successful
    end
  end

  describe "GET /partners index content" do
    let!(:partners) do
      Array.new(5) do
        address = create(:address, neighbourhood: ward)
        create(:partner, address:)
      end
    end

    it "shows page title with site name" do
      get partners_url(host: "#{site.slug}.lvh.me")
      expect(response.body).to include("<title>Partners | #{site.name}</title>")
    end

    it "shows partners header" do
      get partners_url(host: "#{site.slug}.lvh.me")
      expect(response.body).to include("Our Partners")
    end

    it "shows partner names and summaries" do
      get partners_url(host: "#{site.slug}.lvh.me")
      partners.each do |partner|
        expect(response.body).to include(partner.name)
        expect(response.body).to include(partner.summary)
      end
    end
  end

  describe "GET /partners with tagged site" do
    let(:tag) { create(:tag) }
    let(:tagged_site) { create(:site, slug: "tagged-site") }
    let!(:tagged_partners) do
      Array.new(3) do
        address = create(:address, neighbourhood: ward)
        partner = create(:partner, address:)
        partner.tags << tag
        partner
      end
    end
    let!(:untagged_partner) do
      address = create(:address, neighbourhood: ward)
      create(:partner, address:)
    end

    before do
      tagged_site.neighbourhoods << ward
      tagged_site.tags << tag
    end

    it "shows only tagged partners" do
      get partners_url(host: "#{tagged_site.slug}.lvh.me")
      expect(response).to be_successful

      tagged_partners.each do |partner|
        expect(response.body).to include(partner.name)
      end

      # Untagged partner should not appear
      expect(response.body).not_to include(untagged_partner.name)
    end
  end

  describe "GET /partners/:id with paginated events" do
    let(:partner) { create(:riverside_partner, address: create(:riverside_address, neighbourhood: ward)) }
    let(:calendar) { create(:calendar, organiser: partner) }

    before do
      # Create enough upcoming events to trigger the paginator code path (threshold is 30)
      31.times do |i|
        create(:event,
               organiser: partner,
               calendar:,
               dtstart: (i + 1).days.from_now.at_beginning_of_hour,
               dtend: (i + 1).days.from_now.at_beginning_of_hour + 2.hours)
      end
    end

    it "renders successfully with the old repeating param" do
      get partner_url(partner, host: "#{site.slug}.lvh.me", params: { repeating: "on" })
      expect(response).to be_successful
    end

    it "renders successfully with the default event types" do
      get partner_url(partner, host: "#{site.slug}.lvh.me")
      expect(response).to be_successful
    end

    it "renders successfully with the old repeating off" do
      get partner_url(partner, host: "#{site.slug}.lvh.me", params: { repeating: "off" })
      expect(response).to be_successful
    end

    it "renders successfully with no event type ticked" do
      get partner_url(partner, host: "#{site.slug}.lvh.me", params: { period: "week", types: [""] })
      expect(response).to be_successful
    end
  end

  describe "GET /partners/:id events browser" do
    let(:partner) { create(:riverside_partner, address: create(:riverside_address, neighbourhood: ward)) }
    let(:calendar) { create(:calendar, organiser: partner) }

    # The full page body also carries a JSON-LD block listing every upcoming
    # event (unrelated to the day-windowed browser), so assertions on what's
    # actually shown are scoped to the events-browser turbo frame itself.
    def events_browser_html
      response.body[%r{<turbo-frame[^>]*id="events-browser"[^>]*>.*?</turbo-frame>}m]
    end

    context "with a handful of events across several days (flat branch)" do
      before do
        10.times do |i|
          create(:event,
                 organiser: partner,
                 calendar:,
                 summary: "Day #{i} Event",
                 dtstart: (i + 1).days.from_now.at_beginning_of_hour,
                 dtend: (i + 1).days.from_now.at_beginning_of_hour + 1.hour)
        end
      end

      it "shows the heading and the total event/day count, before the days limit" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")

        expect(response.body).to include("Upcoming events")
        expect(response.body).to include("10 events")
        expect(response.body).to include("across 10 days")
      end

      it "shows only the first 4 days by default, with a show-more-days link" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")
        html = events_browser_html

        expect(html).to include("Day 0 Event")
        expect(html).to include("Day 3 Event")
        expect(html).not_to include("Day 4 Event")

        more = Capybara.string(html).find_link("Show 4 more days")
        expect(more[:href]).to include("days=8")
        expect(more["data-turbo-frame"]).to eq("events-browser")
      end

      it "closes the browser with the show-more link and puts the feed and export in the page actions" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")
        hrefs = page_actions_links.map { |a| a[:href] }

        expect(Capybara.string(events_browser_html).all("a").last.text).to eq("Show 4 more days")
        expect(hrefs.size).to eq(3)
        expect(hrefs[0]).to include(".ics")
        expect(hrefs[1]).to include(".csv")
        expect(hrefs[2]).to eq("https://placecal.org/partners/#{partner.slug}")
        expect(response.body.scan(".ics").size).to eq(1)
      end

      it "appends the next days when days is requested explicitly" do
        get partner_url(partner, host: "#{site.slug}.lvh.me", params: { days: 8 })
        html = events_browser_html

        expect(html).to include("Day 0 Event")
        expect(html).to include("Day 7 Event")
        expect(html).not_to include("Day 8 Event")
        expect(html).to include("Show 2 more days")
      end

      it "shows the one-off and repeating checkboxes, ticked, under a Show label" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")

        group = Capybara.string(response.body).find("[data-part='events-types'][role='group']")
        expect(group).to have_css("##{group['aria-labelledby']}", text: "Show")
        expect(group).to have_checked_field("One-off")
        expect(group).to have_checked_field("Regular")
      end
    end

    context "with many events (paginated branch, default upcoming period)" do
      before do
        31.times do |i|
          create(:event,
                 organiser: partner,
                 calendar:,
                 dtstart: (i + 1).days.from_now.at_beginning_of_hour,
                 dtend: (i + 1).days.from_now.at_beginning_of_hour + 1.hour)
        end
      end

      it "still shows the heading and total count, windowed by day" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")

        expect(response.body).to include("Upcoming events")
        expect(response.body).to include("across")
        expect(response.body).to include("Show 4 more days")
      end
    end

    context "with more upcoming events than EventsQuery::FUTURE_LIMIT" do
      before do
        60.times do |i|
          start = ((i / 5) + 1).days.from_now.at_beginning_of_day + 9.hours + (i % 5).hours
          create(:event, organiser: partner, calendar:,
                         summary: format("Busy Event %02d", i), dtstart: start, dtend: start + 30.minutes)
        end
      end

      it "reports the real total, not the capped one" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")

        expect(response.body).to include("60 events")
        expect(response.body).to include("across 12 days")
        expect(events_browser_html.scan("Busy Event").size).to eq(20)
      end

      it "reveals events past the 50th when more days are requested" do
        get partner_url(partner, host: "#{site.slug}.lvh.me", params: { days: 12 })
        html = events_browser_html

        expect(html.scan("Busy Event").size).to eq(60)
        expect(html).to include("Busy Event 59")
        expect(html).not_to include("more day")
      end
    end
  end

  describe "GET /partners/:id for a parent and its child" do
    let(:parent) { create(:partner, name: "Riverside University", address: create(:address, neighbourhood: ward)) }
    let!(:child) { create(:partner, name: "Riverside Museum", parent:, address: create(:address, neighbourhood: ward)) }

    def event_for(partner, summary)
      create(:event, organiser: partner, calendar: create(:calendar, organiser: partner), summary:,
                     dtstart: 1.day.from_now.at_beginning_of_hour, dtend: 1.day.from_now.at_beginning_of_hour + 1.hour)
    end

    before do
      event_for(parent, "University Lecture")
      event_for(child, "Museum Tour")
    end

    def events_browser_html
      response.body[%r{<turbo-frame[^>]*id="events-browser"[^>]*>.*?</turbo-frame>}m]
    end

    it "lists the child and includes the child's events on the parent page" do
      get partner_url(parent, host: "#{site.slug}.lvh.me")

      expect(Capybara.string(response.body)).to have_css("h2 a", text: "Riverside Museum")
      expect(events_browser_html).to include("University Lecture", "Museum Tour")
      expect(response.body).to include("2 events")
    end

    it "includes the child's events in the parent's CSV export" do
      get partner_url(parent, host: "lvh.me", format: :csv)

      expect(CSV.parse(response.body, headers: true).pluck("Title")).to contain_exactly("University Lecture", "Museum Tour")
    end

    it "links the child page to its parent and shows only the child's events" do
      get partner_url(child, host: "#{site.slug}.lvh.me")

      expect(response.parsed_body.at_css("a[href='/partners/#{parent.slug}']").text).to eq("Riverside University")
      expect(response.body).to include("Part of")
      expect(events_browser_html).to include("Museum Tour")
      expect(events_browser_html).not_to include("University Lecture")
    end
  end

  describe "GET /partners/:id period defaulting" do
    let(:partner) { create(:riverside_partner, address: create(:riverside_address, neighbourhood: ward)) }
    let(:calendar) { create(:calendar, organiser: partner) }

    context "with many events" do
      before do
        31.times do |i|
          create(:event,
                 organiser: partner,
                 calendar:,
                 dtstart: (i + 1).days.from_now.at_beginning_of_hour,
                 dtend: (i + 1).days.from_now.at_beginning_of_hour + 1.hour)
        end
      end

      it "defaults to upcoming period" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")
        expect(response).to be_successful
        expect(response.body).to include("period=upcoming")
      end

      it "shows Upcoming tab" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")
        expect(response.body).to include("Upcoming")
      end
    end

    context "with sparse events (month date tabs)" do
      before do
        31.times do |i|
          create(:event,
                 organiser: partner,
                 calendar:,
                 dtstart: ((i * 2) + 1).days.from_now.at_beginning_of_hour,
                 dtend: ((i * 2) + 1).days.from_now.at_beginning_of_hour + 1.hour)
        end
      end

      it "uses month stepping for date tabs" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")
        expect(response).to be_successful
        expect(response.body).to include("period=month")
      end
    end

    context "with dense events (week date tabs)" do
      before do
        31.times do |i|
          create(:event,
                 organiser: partner,
                 calendar:,
                 dtstart: ((i % 6) + 1).days.from_now.at_beginning_of_hour + i.hours,
                 dtend: ((i % 6) + 1).days.from_now.at_beginning_of_hour + i.hours + 1.hour)
        end
      end

      it "uses week stepping for date tabs" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")
        expect(response).to be_successful
        expect(response.body).to include("period=week")
      end
    end

    context "with events only in future months" do
      before do
        31.times do |i|
          create(:event,
                 organiser: partner,
                 calendar:,
                 dtstart: (35 + i).days.from_now.at_beginning_of_hour,
                 dtend: (35 + i).days.from_now.at_beginning_of_hour + 1.hour)
        end
      end

      it "still shows events via Upcoming tab" do
        get partner_url(partner, host: "#{site.slug}.lvh.me")
        expect(response).to be_successful
        expect(response.body).to include("Upcoming")
        # Upcoming shows next 10 events regardless of month
        expect(response.body).to match(/class="[^"]*h-event[^"]*"/)
      end
    end
  end

  describe "directory partners index" do
    it "serves directory partners page on base domain" do
      get partners_url(host: "lvh.me")
      expect(response).to be_successful
    end

    context "with A-Z sort" do
      let!(:az_partners) do
        %w[Alpha Bravo Charlie].map do |name|
          create(:partner, name:, address: create(:address, neighbourhood: ward))
        end
      end

      it "returns all partners without pagination" do
        get partners_url(host: "lvh.me", params: { sort: "name" })
        expect(response).to be_successful
        expect(response.body).to include("Alpha")
        expect(response.body).to include("Charlie")
      end

      it "filters by letter" do
        get partners_url(host: "lvh.me", params: { sort: "name", letter: "A" })
        expect(response).to be_successful
        expect(response.body).to include("Alpha")
        expect(response.body).not_to include("Bravo")
      end

      it "shows filter count when letter selected" do
        get partners_url(host: "lvh.me", params: { sort: "name", letter: "C" })
        expect(response.body).to include("Showing")
      end
    end

    describe "directory partner listing cards" do
      let!(:partner_with_summary) do
        create(:partner, name: "Summary Partner", summary: "A great community organisation")
      end
      let!(:partner_without_summary) do
        create(:partner, name: "Bare Partner", summary: nil, description: nil)
      end

      it "shows summary snippet on partner cards" do
        get partners_url(host: "lvh.me")
        expect(response.body).to include("A great community organisation")
      end

      it "renders cards without summary gracefully" do
        get partners_url(host: "lvh.me")
        expect(response).to be_successful
        expect(response.body).to include("Bare Partner")
      end
    end
  end

  describe "directory partner show page" do
    context "with full contact details" do
      let(:partner) { create(:riverside_partner, address: create(:riverside_address, neighbourhood: ward)) }

      it "shows contact card with all fields" do
        get partner_url(partner, host: "lvh.me")
        expect(response).to be_successful
        expect(response.body).to include("Get in touch")
        expect(response.body).to include(partner.public_email)
        expect(response.body).to include(partner.public_phone)
      end

      it "shows social media links" do
        get partner_url(partner, host: "lvh.me")
        partner.social_profiles.each do |link|
          expect(response.body).to include(%(href="#{link.url}"))
          expect(response.body).to include("#{link.label}<span class=\"sr-only\"> on #{link.name}</span>")
        end
      end
    end

    context "with no contact details" do
      let(:partner) do
        create(:partner,
               public_email: nil, public_phone: nil, url: nil,
               social_links: [])
      end

      it "hides contact card" do
        get partner_url(partner, host: "lvh.me")
        expect(response).to be_successful
        expect(response.body).not_to include('data-icon-name="contact_phone"')
        expect(response.body).not_to include('data-icon-name="contact_email"')
        expect(response.body).not_to include('data-icon-name="contact_website"')
      end
    end

    context "with categories" do
      let(:partner) { create(:partner) }
      let(:category) { create(:category_tag, name: "Youth Services") }

      before { partner.categories << category }

      it "shows categories card" do
        get partner_url(partner, host: "lvh.me")
        expect(response.body).to include("Categories")
        expect(response.body).to include("Youth Services")
      end
    end

    context "without categories" do
      let(:partner) { create(:partner) }

      it "hides categories card" do
        get partner_url(partner, host: "lvh.me")
        expect(response.body).not_to include("Categories")
      end
    end

    context "with neighbourhood" do
      let(:partner) { create(:riverside_partner, address: create(:riverside_address, neighbourhood: ward)) }

      it "shows neighbourhood breadcrumb" do
        get partner_url(partner, host: "lvh.me")
        expect(response.body).to include("Neighbourhood")
      end

      it "shows last 3 levels of neighbourhood hierarchy in kicker" do
        get partner_url(partner, host: "lvh.me")
        path = partner.address.neighbourhood.path.last(3).map(&:name)
        path.each do |ancestor|
          expect(response.body).to include(ancestor)
        end
      end
    end

    context "with partnerships that contain the partner" do
      let(:partner) { create(:partner, address: create(:address, neighbourhood: ward)) }
      let!(:named_site) { create(:site, name: "Named Partnership", is_published: true, place_name: "Hulme") }
      let!(:unnamed_site) { create(:site, name: "Unnamed Partnership", is_published: true) }

      before do
        named_site.sites_neighbourhoods.create!(neighbourhood: ward, relation_type: "Primary")
        unnamed_site.sites_neighbourhoods.create!(neighbourhood: ward, relation_type: "Primary")
      end

      def sidebar_link(site)
        Capybara.string(response.body).find("a[href='#{site.canonical_url}/partners/#{partner.slug}']")
      end

      it "shows each partnership's place name and nothing when it is blank" do
        get partner_url(partner, host: "lvh.me")
        expect(sidebar_link(named_site).text).to include("Hulme")
        expect(sidebar_link(unnamed_site).text.strip).to eq("Unnamed Partnership\u2197")
      end
    end

    context "with service areas" do
      let(:partner) { create(:ashton_service_area_partner) }

      it "shows service area text in location section" do
        get partner_url(partner, host: "lvh.me")
        expect(response).to be_successful
        expect(response.body).to include("Serves")
      end

      it "shows last 3 levels of service area hierarchy in kicker" do
        get partner_url(partner, host: "lvh.me")
        path = partner.service_area_neighbourhoods.first.path.last(3).map(&:name)
        path.each do |ancestor|
          expect(response.body).to include(ancestor)
        end
      end
    end

    context "with opening times" do
      let(:opening_times_json) do
        [
          { dayOfWeek: "https://schema.org/Monday", opens: "09:00", closes: "17:00" },
          { dayOfWeek: "https://schema.org/Wednesday", opens: "10:00", closes: "20:00" }
        ].to_json
      end
      let(:partner) { create(:partner, opening_times: opening_times_json) }

      it "shows opening times card" do
        get partner_url(partner, host: "lvh.me")
        expect(response).to be_successful
        expect(response.body).to include("Opening times")
        expect(response.body).to include("Monday")
        expect(response.body).to include("Wednesday")
      end
    end

    context "without opening times" do
      let(:partner) { create(:partner, opening_times: "[]") }

      it "hides opening times card" do
        get partner_url(partner, host: "lvh.me")
        expect(response.body).not_to include("Opening times")
      end
    end

    context "with accessibility info" do
      let(:partner) { create(:partner, accessibility_info: "Wheelchair ramp at main entrance") }

      it "shows accessibility section" do
        get partner_url(partner, host: "lvh.me")
        expect(response.body).to include("Accessibility info")
        expect(response.body).to include("Wheelchair ramp at main entrance")
      end
    end

    context "without accessibility info" do
      let(:partner) { create(:partner) }

      it "hides accessibility section" do
        get partner_url(partner, host: "lvh.me")
        expect(response.body).not_to include("accessibility-info")
      end
    end

    context "with no events and no calendar" do
      let(:partner) { create(:partner) }

      it "hides events section entirely" do
        get partner_url(partner, host: "lvh.me")
        expect(response.body).not_to include("Upcoming events")
      end
    end

    context "with few events (under overflow threshold)" do
      let(:partner) { create(:riverside_partner, address: create(:riverside_address, neighbourhood: ward)) }
      let(:calendar) { create(:calendar, organiser: partner) }

      before do
        5.times do |i|
          create(:event,
                 organiser: partner,
                 calendar:,
                 dtstart: (i + 1).days.from_now.at_beginning_of_hour,
                 dtend: (i + 1).days.from_now.at_beginning_of_hour + 1.hour)
        end
      end

      it "shows all events without overflow toggle" do
        get partner_url(partner, host: "lvh.me")
        expect(response.body).to include("Upcoming events")
        expect(response.body).not_to include("more events")
      end
    end

    context "with many events (over overflow threshold)" do
      let(:partner) { create(:riverside_partner, address: create(:riverside_address, neighbourhood: ward)) }
      let(:calendar) { create(:calendar, organiser: partner) }

      before do
        15.times do |i|
          create(:event,
                 organiser: partner,
                 calendar:,
                 dtstart: (i + 1).days.from_now.at_beginning_of_hour,
                 dtend: (i + 1).days.from_now.at_beginning_of_hour + 1.hour)
        end
      end

      it "shows overflow toggle with remaining count" do
        get partner_url(partner, host: "lvh.me")
        expect(response.body).to include("Upcoming events")
        expect(response.body).to include("Show 5 more events")
      end
    end

    context "share and subscribe card" do
      let(:partner) { create(:partner, name: "Test Org") }

      it "always shows share card with URL and iCal link" do
        get partner_url(partner, host: "lvh.me")
        expect(response.body).to include("Share &amp; subscribe")
        expect(response.body).to include("placecal.org/partners/#{partner.slug}")
        expect(response.body).to include("Subscribe via iCal")
      end
    end

    context "with containing sites (partnerships)" do
      let(:partner) { create(:riverside_partner, address: create(:riverside_address, neighbourhood: ward)) }
      let(:partnership_site) { create(:site, slug: "test-partnership", name: "Test Partnership", is_published: true) }

      before do
        partnership_site.neighbourhoods << partner.address.neighbourhood
      end

      it "shows partnerships card" do
        get partner_url(partner, host: "lvh.me")
        expect(response.body).to include("Part of")
        expect(response.body).to include("partnership")
        expect(response.body).to include("Test Partnership")
      end
    end

    context "minimal partner (address only)" do
      let(:partner) do
        create(:partner, summary: nil, description: nil,
                         public_email: nil, public_phone: nil, url: nil,
                         social_links: [])
      end

      it "renders without errors" do
        get partner_url(partner, host: "lvh.me")
        expect(response).to be_successful
        expect(response.body).to include(partner.name)
      end

      it "shows only location and share cards" do
        get partner_url(partner, host: "lvh.me")
        expect(response.body).not_to include('data-icon-name="contact_phone"')
        expect(response.body).not_to include('data-icon-name="contact_email"')
        expect(response.body).not_to include("Upcoming events")
        expect(response.body).not_to include("Categories")
        expect(response.body).to include("Share &amp; subscribe")
      end
    end
  end

  describe "GET /partners with search" do
    let!(:food_bank) { create(:partner, name: "Riverside Food Bank", address: create(:address, neighbourhood: ward)) }
    let!(:youth_club) { create(:partner, name: "Riverside Youth Club", address: create(:address, neighbourhood: ward)) }

    it "narrows the list to matching partners" do
      get partners_url(host: "#{site.slug}.lvh.me", params: { q: "Food Bank" })

      expect(response).to be_successful
      expect(response.body).to include(food_bank.name)
      expect(response.body).not_to include(youth_club.name)
    end

    it "keeps the searched value in the search field" do
      get partners_url(host: "#{site.slug}.lvh.me", params: { q: "Food Bank" })

      expect(response.body).to include('name="q"')
      expect(response.body).to match(/name="q"[^>]*value="Food Bank"/)
    end
  end

  describe "GET /partners with search and region" do
    let(:region_site) { create(:site, slug: "search-regions") }
    let(:region_ward) { create(:riverside_ward) }
    let(:north_tag) { create(:partnership, name: "North") }
    let(:south_tag) { create(:partnership, name: "South") }
    let!(:north_food_bank) do
      partner = create(:partner, name: "North Food Bank", address: create(:address, neighbourhood: region_ward))
      partner.tags << north_tag
      partner
    end
    let!(:south_food_bank) do
      partner = create(:partner, name: "South Food Bank", address: create(:address, neighbourhood: region_ward))
      partner.tags << south_tag
      partner
    end

    before do
      region_site.neighbourhoods << region_ward
      region_site.tags << north_tag
      region_site.tags << south_tag
    end

    it "keeps the region filter active alongside a search" do
      get partners_url(host: "#{region_site.slug}.lvh.me", params: { region: north_tag.slug, q: "Food Bank" })

      expect(response).to be_successful
      expect(response.body).to include(north_food_bank.name)
      expect(response.body).not_to include(south_food_bank.name)
      expect(response.body).to match(/<input[^>]*type="hidden"[^>]*name="region"[^>]*value="#{north_tag.slug}"/)
    end
  end

  describe "region filter" do
    let(:region_site) { create(:site, slug: "regions") }
    let(:region_ward) { create(:riverside_ward) }
    let(:north_tag) { create(:partnership, name: "North") }
    let(:south_tag) { create(:partnership, name: "South") }
    let!(:north_partner) { create(:partner, name: "North Partner", address: create(:address, neighbourhood: region_ward)) }
    let!(:south_partner) { create(:partner, name: "South Partner", address: create(:address, neighbourhood: region_ward)) }

    before do
      region_site.neighbourhoods << region_ward
      region_site.tags << north_tag
      north_partner.tags << north_tag
    end

    context "when the site has one partnership tag" do
      it "does not show the region control" do
        get partners_url(host: "regions.lvh.me")

        expect(response).to be_successful
        expect(response.body).not_to include('data-scope="region-filter"')
      end
    end

    context "when the site has two partnership tags" do
      before do
        region_site.tags << south_tag
        south_partner.tags << south_tag
      end

      it "shows the region control" do
        get partners_url(host: "regions.lvh.me")

        expect(response.body).to include('data-scope="region-filter"')
      end

      it "filters partners to the selected region" do
        get partners_url(host: "regions.lvh.me", region: north_tag.slug)

        expect(response.body).to include("North Partner")
        expect(response.body).not_to include("South Partner")
      end

      it "ignores an unknown region slug" do
        get partners_url(host: "regions.lvh.me", region: "nowhere")

        expect(response).to be_successful
        expect(response.body).to include("North Partner")
        expect(response.body).to include("South Partner")
      end

      it "advances the URL when the partner list frame is swapped" do
        get partners_url(host: "regions.lvh.me")

        frame = response.body[/<turbo-frame[^>]*id="partner_previews"[^>]*>/]

        expect(frame).to be_present
        expect(frame).to include('data-turbo-action="advance"')
      end

      it "carries the region on the site navigation links" do
        get partners_url(host: "regions.lvh.me", region: south_tag.slug)

        expect(response.body).to include(%(href="/events?region=#{south_tag.slug}"))
        expect(response.body).to include(%(href="/partners?region=#{south_tag.slug}"))
      end
    end
  end

  it "404s the old partner embed URLs" do
    get "http://#{site.slug}.lvh.me/partners/anything/embed"
    expect(response).to have_http_status(:not_found)
    get "http://#{site.slug}.lvh.me/places/anything/embed"
    expect(response).to have_http_status(:not_found)
  end
end
