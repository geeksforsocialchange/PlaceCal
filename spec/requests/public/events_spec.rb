# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Public Events", type: :request do
  let(:site) { create(:site, slug: "test-site") }
  let(:ward) { create(:riverside_ward) }
  # Must use same ward instance - create partner with address in our ward
  let(:address) { create(:address, neighbourhood: ward) }
  let(:partner) { create(:partner, address:) }

  before do
    site.neighbourhoods << ward
  end

  describe "GET /events" do
    let!(:events) do
      create_list(:event, 5,
                  organiser: partner,
                  dtstart: 1.day.from_now,
                  address:)
    end

    it "returns successful response" do
      get events_url(host: "#{site.slug}.lvh.me")
      expect(response).to be_successful
    end

    it "keeps the listing indexable for crawlers that accept anything, but not its feeds" do
      get events_url(host: "#{site.slug}.lvh.me"), headers: { "Accept" => "*/*" }
      expect(response.headers["X-Robots-Tag"]).to be_nil

      get events_url(host: "#{site.slug}.lvh.me", format: :csv)
      expect(response.headers["X-Robots-Tag"]).to eq("noindex")
    end

    it "displays events" do
      get events_url(host: "#{site.slug}.lvh.me")
      events.each do |event|
        expect(response.body).to include(event.summary)
      end
    end

    it "treats percent signs in directory search queries literally" do
      literal_match = create(:event, organiser: partner, summary: "Tea dance 50% off", dtstart: 1.day.from_now, address:)
      wildcard_match = create(:event, organiser: partner, summary: "Tea dance 50 percent off", dtstart: 1.day.from_now, address:)

      get events_url(host: "lvh.me", q: "50%")

      expect(response.body).to include(literal_match.summary)
      expect(response.body).not_to include(wildcard_match.summary)
    end

    it "treats underscores in directory search queries literally" do
      literal_match = create(:event, organiser: partner, summary: "Rock_n_roll dance", dtstart: 1.day.from_now, address:)
      wildcard_match = create(:event, organiser: partner, summary: "Rock-n-roll dance", dtstart: 1.day.from_now, address:)

      get events_url(host: "lvh.me", q: "Rock_n_roll")

      expect(response.body).to include(literal_match.summary)
      expect(response.body).not_to include(wildcard_match.summary)
    end

    it "shows the iCal and CSV export links under the events box" do
      get events_url(host: "#{site.slug}.lvh.me")

      meta = Nokogiri::HTML(response.body).at_css("[data-scope='meta'][data-part='root']")
      ical_link = meta.css("a").find { |a| a.text.include?("Subscribe") }
      csv_link = meta.css("a").find { |a| a.text.include?("Download as CSV") }

      expect(ical_link["href"]).to eq(events_url(host: "#{site.slug}.lvh.me", protocol: "webcal", format: :ics))
      expect(csv_link["href"]).to eq(events_url(host: "#{site.slug}.lvh.me", format: :csv, period: "future", sort: "time"))
    end

    it "has no permalink, since the listing has no single page on placecal.org" do
      get events_url(host: "#{site.slug}.lvh.me")

      meta = Nokogiri::HTML(response.body).at_css("[data-scope='meta'][data-part='root']")
      expect(meta.css("a").map(&:text)).not_to include("Permalink")
    end
  end

  describe "GET /events.csv" do
    let!(:upcoming_event) do
      create(:event,
             organiser: partner,
             summary: "Tea Dance",
             dtstart: 2.days.from_now.at_beginning_of_hour,
             dtend: 2.days.from_now.at_beginning_of_hour + 2.hours,
             address:)
    end
    let!(:past_event) do
      create(:event,
             organiser: partner,
             summary: "Ancient History",
             dtstart: 2.days.ago.at_beginning_of_hour,
             dtend: 2.days.ago.at_beginning_of_hour + 1.hour,
             address:)
    end

    def parsed_csv
      get events_url(host: "#{site.slug}.lvh.me", format: :csv, period: "future")
      expect(response).to be_successful
      CSV.parse(response.body, headers: true)
    end

    it "returns a CSV attachment with the Canva Bulk Create header row" do
      get events_url(host: "#{site.slug}.lvh.me", format: :csv, period: "future")

      expect(response).to be_successful
      expect(response.media_type).to eq("text/csv")
      expect(response.headers["Content-Disposition"]).to include("#{site.slug}-events.csv")
      expect(CSV.parse(response.body, headers: true).headers).to eq(
        ["Title", "Date", "Time", "Location", "Organiser", "More info", "Description"]
      )
    end

    it "includes upcoming events matching the current filters" do
      titles = parsed_csv.map { |r| r["Title"] }
      expect(titles).to include("Tea Dance")
    end

    it "excludes events outside the filtered period" do
      titles = parsed_csv.map { |r| r["Title"] }
      expect(titles).not_to include("Ancient History")
    end
  end

  describe "GET /events/:id" do
    let(:event) do
      create(:event,
             organiser: partner,
             summary: "Test Event",
             dtstart: 1.day.from_now,
             address:)
    end

    it "shows the event details" do
      get event_url(event, host: "#{site.slug}.lvh.me")
      expect(response).to be_successful
      expect(response.body).to include(event.summary)
    end

    it "shows the event details using a link with slug" do
      get event_url(event.to_param, host: "#{site.slug}.lvh.me")
      expect(response).to be_successful
      expect(response.body).to include(event.summary)
    end

    it "shows partner information" do
      get event_url(event, host: "#{site.slug}.lvh.me")
      expect(response.body).to include(partner.name)
    end

    context "with an image" do
      before { event.update!(image: Rack::Test::UploadedFile.new(file_fixture("good-cat-picture.jpg"), "image/jpeg")) }

      it "shows it beside the description, as a partner page does, named after the event" do
        get event_url(event, host: "#{site.slug}.lvh.me")
        img = Nokogiri::HTML(response.body).at_css('[data-scope="event-details"][data-part="aside"] [data-part="image"] img')

        expect(img["src"]).to eq(event.image.url)
        expect(img["alt"]).to eq("Test Event")
      end

      it "shows it at the top of the directory page's sidebar" do
        get event_url(event, host: "lvh.me")
        first = Nokogiri::HTML(response.body).at_css("aside").element_children.first

        expect(first.at_css("img")["src"]).to eq(event.image.url)
      end
    end

    it "shows no image when the event has none" do
      get event_url(event, host: "#{site.slug}.lvh.me")
      expect(Nokogiri::HTML(response.body).at_css('[data-scope="event-details"][data-part="image"]')).to be_nil
    end

    context "with a meeting link" do
      before { event.update!(online_address: create(:online_address, url: "https://meet.google.com/abc-defg-hij", link_type: "direct")) }

      it "names the service in the hero and on the join button" do
        get event_url(event, host: "lvh.me")
        doc = Nokogiri::HTML(response.body)
        expect(doc.at_css('[data-scope="page-hero"][data-part="root"]').text).to include("Google Meet")
        expect(doc.at_xpath('//a[normalize-space()="Join on Google Meet"]')["href"]).to eq("https://meet.google.com/abc-defg-hij")
      end
    end

    it "names the neighbourhood once, in the sidebar, not again under the address" do
      get event_url(event, host: "lvh.me")

      where_section = Nokogiri::HTML(response.body).at_xpath('//h2[contains(., "Where")]/..')
      expect(where_section.text).not_to include(ward.shortname)
      expect(response.body).to include(ward.shortname)
    end

    it "canonicalises to the directory apex, not the site subdomain" do
      get event_url(event, host: "#{site.slug}.lvh.me")
      expect(response.body).to include(
        %(<link rel="canonical" href="https://placecal.org/events/#{event.to_param}">),
        %("@id":"https://placecal.org/events/#{event.to_param}")
      )
    end

    context "when the site is served on its own domain" do
      let(:site) { create(:site, slug: "trans-dimension", domain: "transdimension.uk") }

      before { serve_hosts("transdimension.uk") }

      it "canonicalises to the domain, with a JSON-LD @id to match" do
        get event_url(event, host: "transdimension.uk")
        expect(response.body).to include(
          %(<link rel="canonical" href="https://transdimension.uk/events/#{event.to_param}">),
          %(<meta property="og:url" content="https://transdimension.uk/events/#{event.to_param}">),
          %("@id":"https://transdimension.uk/events/#{event.to_param}"),
          %("@id":"https://transdimension.uk/partners/#{partner.slug}")
        )
      end

      it "links the permalink to the domain" do
        get event_url(event, host: "transdimension.uk")
        link = Nokogiri::HTML(response.body).css("[data-scope='meta'] a").find { it.text == I18n.t("components.meta.permalink") }
        expect(link["href"]).to eq("https://transdimension.uk/events/#{event.to_param}")
      end

      it "names an organiser from outside the site on the directory" do
        outsider = create(:partner, address: create(:address, neighbourhood: create(:oldtown_ward)))
        event.update!(organiser: outsider)

        get event_url(event, host: "transdimension.uk")
        expect(response.body).to include(%("@id":"https://placecal.org/partners/#{outsider.slug}"))
      end
    end

    it "keeps feeds out of search results" do
      get event_url(event, host: "#{site.slug}.lvh.me", format: :ics)
      expect(response.headers["X-Robots-Tag"]).to eq("noindex")
    end

    it "keeps the page indexable for crawlers that accept anything" do
      get event_url(event, host: "#{site.slug}.lvh.me"), headers: { "Accept" => "*/*" }
      expect(response.media_type).to eq("text/html")
      expect(response.headers["X-Robots-Tag"]).to be_nil
    end

    it "leads a very short description with the date" do
      event.update!(description: "Bring snacks.")
      get event_url(event, host: "#{site.slug}.lvh.me")
      description = Nokogiri::HTML(response.body).at_css("meta[name='description']")["content"]
      expect(description).to start_with("Test Event on ").and end_with("Bring snacks.")
    end

    it "does not noindex upcoming events" do
      get event_url(event, host: "#{site.slug}.lvh.me")
      expect(response.body).not_to include('<meta name="robots"')
    end

    it "noindexes past events" do
      past_event = create(:event,
                          organiser: partner,
                          dtstart: 2.days.ago,
                          dtend: 2.days.ago + 1.hour,
                          address:)
      get event_url(past_event, host: "#{site.slug}.lvh.me")
      expect(response).to be_successful
      expect(response.body).to include(%(<meta name="robots" content="noindex">))
    end

    # Page actions row (Components::Sites::PageActions, #3368): organiser's other
    # events, add to calendar, back to the events index.
    describe "the page actions row" do
      def page_actions
        Nokogiri::HTML(response.body).at_css("nav[data-scope='page-actions']")
      end

      it "lists add-to-calendar and the permalink in the meta band on a core theme" do
        get event_url(event, host: "#{site.slug}.lvh.me")

        links = page_actions.css("a[data-scope='page-actions'][data-part='link']")
        expect(page_actions["data-variant"]).to eq("meta-band")
        expect(links.map(&:text)).to include(I18n.t("events.show.add_to_calendar"), I18n.t("components.meta.permalink"))
        expect(links.map(&:text)).not_to include(I18n.t("events.show.go_back"), I18n.t("events.show.organiser_events", name: partner.name))
        expect(links.find { |a| a.text == I18n.t("events.show.add_to_calendar") }[:href])
          .to eq(event_url(event, host: "#{site.slug}.lvh.me", protocol: :webcal, format: :ics))
      end

      # `organiser_id` is NOT NULL at the database level (see db/schema.rb),
      # so a real event can never actually reach the "no organiser" branch of
      # render_page_actions; the `if event.organiser` guard exists purely
      # for parity with the other organiser checks already in this file
      # (hero_breadcrumbs, render_organiser_contact_card), which have the
      # same guard and the same lack of a "no organiser" spec for it.
    end

    describe "the more from organiser section" do
      def more_from
        Nokogiri::HTML(response.body).at_css("section[data-scope='event-details'][data-part='more']")
      end

      it "lists another upcoming event from the same organiser" do
        create(:event, organiser: partner, summary: "Second Event", dtstart: 2.days.from_now, address:)
        get event_url(event, host: "#{site.slug}.lvh.me")

        expect(more_from.at_css("h2").text).to eq(I18n.t("events.show.more_from", name: partner.name))
        expect(more_from.css("[data-scope='event-row'][data-part='root']").map(&:text)).to contain_exactly(a_string_including("Second Event"))
      end

      it "is absent when the organiser has no other upcoming event" do
        get event_url(event, host: "#{site.slug}.lvh.me")

        expect(more_from).to be_nil
      end

      it "leaves out the organiser's events that are not on this site" do
        offsite_organiser = create(:partner, address: create(:address, neighbourhood: create(:oldtown_ward)))
        onsite_event = create(:event, organiser: offsite_organiser, place: partner, dtstart: 1.day.from_now, address:)
        create(:event, organiser: offsite_organiser, summary: "Elsewhere Event", dtstart: 2.days.from_now,
                       address: offsite_organiser.address)
        get event_url(onsite_event, host: "#{site.slug}.lvh.me")

        expect(more_from).to be_nil
      end
    end

    it "marks every declared event-details part, and declares its tokens, when the event has a venue, a webpage, an online link, an image and a sibling event" do
      venue = create(:partner, name: "The Venue", address:)
      full_event = create(:event, organiser: partner, place: venue, publisher_url: "https://example.org/event",
                                  dtstart: 1.day.from_now, address:, online_address: create(:online_address),
                                  image: Rack::Test::UploadedFile.new(file_fixture("good-cat-picture.jpg"), "image/jpeg"))
      create(:event, organiser: partner, dtstart: 2.days.from_now, address:)
      get event_url(full_event, host: "#{site.slug}.lvh.me")

      html = Nokogiri::HTML(response.body)
      # contact-name and organiser are for extension themes only; spec/requests/public/event_details_spec.rb covers them
      expect(html.css('[data-scope="event-details"]').map { it["data-part"] }.uniq).to match_array(PlaceCal::Theming.contract["event-details"][:parts] - %w[contact-name organiser])
      expect(ThemingTokens.read_by(html, "event-details") - PlaceCal::Theming.contract["event-details"][:tokens]).to be_empty
    end

    it "has no back link or neighbourhood line in the hero" do
      get event_url(event, host: "#{site.slug}.lvh.me")
      html = Nokogiri::HTML(response.body)

      expect(html.at_css('[data-scope="hero"] a[href="/events"]')).to be_nil
      expect(html.at_css('[data-scope="event"][data-part="detail"][data-variant="neighbourhood"]')).to be_nil
    end
  end

  describe "GET /events/:id for an event at a place with no address" do
    let(:place) { create(:ashton_service_area_partner, name: "Addressless Place").tap { |p| p.reload.clear_address! } }
    let(:event) do
      create(:event, organiser: partner, place:, address: nil, dtstart: 1.day.from_now,
                     calendar: create(:calendar, strategy: "place", place:))
    end

    ["test-site.lvh.me", "lvh.me"].each do |host|
      it "renders the place without a map on #{host}" do
        get event_url(event, host:)
        expect(response).to be_successful
        expect(response.body).to include("Addressless Place")
        expect(response.body).not_to include('data-controller="leaflet"')
      end
    end
  end

  describe "GET /events/:id for an event not on this site" do
    # Organised by a partner in a ward the site does not own (issue #1722)
    let(:offsite_address) { create(:address, neighbourhood: create(:oldtown_ward)) }
    let(:offsite_partner) { create(:partner, address: offsite_address) }
    let(:offsite_event) do
      create(:event,
             organiser: offsite_partner,
             dtstart: 1.day.from_now,
             address: offsite_address)
    end

    it "301-redirects to the canonical directory URL" do
      get event_url(offsite_event, host: "#{site.slug}.lvh.me")
      expect(response).to redirect_to("https://placecal.org/events/#{offsite_event.to_param}")
      expect(response).to have_http_status(:moved_permanently)
    end

    it "still renders on the directory apex" do
      get event_url(offsite_event, host: "lvh.me")
      expect(response).to be_successful
    end

    it "preserves the format so ics feed subscriptions keep working" do
      get event_url(offsite_event, host: "#{site.slug}.lvh.me", format: :ics)
      expect(response).to redirect_to("https://placecal.org/events/#{offsite_event.to_param}.ics")
    end
  end

  describe "GET /events with date filter" do
    let!(:today_event) do
      create(:event,
             organiser: partner,
             summary: "Today Event",
             dtstart: Time.current.beginning_of_day + 10.hours,
             address:)
    end
    let!(:future_event) do
      create(:event,
             organiser: partner,
             summary: "Future Event",
             dtstart: 7.days.from_now,
             address:)
    end

    it "filters events by date" do
      get events_url(host: "#{site.slug}.lvh.me", params: { date: Date.current.to_s })
      expect(response).to be_successful
    end
  end

  describe "GET /events/:year/:month/:day" do
    let!(:event) do
      create(:event,
             organiser: partner,
             summary: "Dated Event",
             dtstart: Time.current.beginning_of_day + 10.hours,
             address:)
    end

    # Request the .text format so the route is exercised through set_day
    # without depending on the compiled stylesheet asset pipeline.
    it "returns successful response for a valid date" do
      # Timecop freezes time to 2022-11-08
      get events_by_date_url(host: "#{site.slug}.lvh.me", year: 2022, month: 11, day: 8, format: :text)
      expect(response).to be_successful
      expect(response.body).to include("Dated Event")
    end

    it "falls back to today instead of erroring for an invalid month" do
      get events_by_date_url(host: "#{site.slug}.lvh.me", year: 2022, month: 13, day: 8, format: :text)
      expect(response).to have_http_status(:ok)
    end

    it "falls back to today instead of erroring for an invalid day" do
      get events_by_date_url(host: "#{site.slug}.lvh.me", year: 2022, month: 11, day: 32, format: :text)
      expect(response).to have_http_status(:ok)
    end
  end

  describe "today's date when the server clock is UTC" do
    around do |example|
      original_tz = ENV.fetch("TZ", nil)
      ENV["TZ"] = "UTC"
      example.run
    ensure
      ENV["TZ"] = original_tz
    end

    def day_listing_at(now, today:, yesterday:)
      create(:event, organiser: partner, address:, summary: "Today's event", dtstart: today.in_time_zone + 10.hours)
      create(:event, organiser: partner, address:, summary: "Yesterday's event",
                     dtstart: yesterday.in_time_zone + 10.hours)
      Timecop.freeze(now)
      get events_url(host: "#{site.slug}.lvh.me", period: "day", format: :text)
    end

    it "uses the London date at 00:30 BST" do
      now = Time.zone.local(2026, 7, 15, 0, 30)
      Timecop.freeze(now) do
        # Guard: the system clock really is a day behind the app's
        expect(Date.today).to eq(Date.new(2026, 7, 14)) # rubocop:disable Rails/Date
        expect(Time.zone.today).to eq(Date.new(2026, 7, 15))
      end

      day_listing_at(now, today: Date.new(2026, 7, 15), yesterday: Date.new(2026, 7, 14))

      expect(response.body).to include("Today's event")
      expect(response.body).not_to include("Yesterday's event")
    end

    it "uses the same date at 00:30 GMT, when London and UTC agree" do
      day_listing_at(Time.zone.local(2026, 1, 15, 0, 30), today: Date.new(2026, 1, 15), yesterday: Date.new(2026, 1, 14))

      expect(response.body).to include("Today's event")
      expect(response.body).not_to include("Yesterday's event")
    end
  end

  describe "GET /events with partner tag filtering" do
    let(:tag) { create(:tag, type: "Facility", name: "Test Facility", slug: "test-facility") }
    let(:tag_site) { create(:site, slug: "tag-site", is_published: true) }

    let(:partner_with_tag) do
      p = create(:partner, name: "Partner with tag", address:)
      p.tags << tag
      p
    end

    let(:partner_without_tag) do
      create(:partner, name: "Partner without tag", address:)
    end

    before do
      # Site has tag and neighbourhood
      tag_site.tags << tag
      tag_site.neighbourhoods << ward

      # Create events for tagged partner
      2.times do |n|
        create(:event,
               organiser: partner_with_tag,
               summary: "Event with tagged partner #{n}",
               dtstart: 1.hour.from_now,
               dtend: 2.hours.from_now,
               address:)
      end

      # Create events for untagged partner
      3.times do |n|
        create(:event,
               organiser: partner_without_tag,
               summary: "Event without tagged partner #{n}",
               dtstart: 1.hour.from_now,
               dtend: 2.hours.from_now,
               address:)
      end
    end

    it "shows only events from partners with matching tags" do
      get events_url(host: "#{tag_site.slug}.lvh.me")
      expect(response).to be_successful

      # Should show events from tagged partner
      expect(response.body).to include("Event with tagged partner")

      # Should NOT show events from untagged partner (site has tag filter)
      expect(response.body).not_to include("Event without tagged partner")
    end
  end

  describe "GET /events index content" do
    let!(:events) do
      create_list(:event, 5,
                  organiser: partner,
                  dtstart: 1.hour.from_now,
                  dtend: 2.hours.from_now,
                  address:)
    end

    it "shows correct page title" do
      get events_url(host: "#{site.slug}.lvh.me")
      expect(response.body).to include("<title>Events | #{site.name}</title>")
    end

    it "shows events header" do
      get events_url(host: "#{site.slug}.lvh.me")
      expect(response.body).to include("Events")
    end
  end

  describe "GET /events/:id webpage button" do
    let(:calendar) { create(:calendar, organiser: partner) }
    let(:event) do
      create(:event, organiser: partner, calendar:, address:, dtstart: 1.day.from_now, dtend: 1.day.from_now + 2.hours,
                     publisher_url: "https://www.eventbrite.co.uk/e/1")
    end

    def button_text
      get event_url(event, host: "#{site.slug}.lvh.me")
      Nokogiri::HTML(response.body).css("a[href='https://www.eventbrite.co.uk/e/1']").map { it.text.strip }
    end

    it "says Book tickets when the calendar is on a ticketing platform" do
      calendar.update_column(:importer_used, "eventbrite") # rubocop:disable Rails/SkipsModelValidations
      expect(button_text).to include(I18n.t("events.show.book_tickets"))
    end

    it "says visit the webpage for other sources" do
      calendar.update_column(:importer_used, "ical") # rubocop:disable Rails/SkipsModelValidations
      expect(button_text).to include(I18n.t("events.show.visit_webpage"))
    end

    it "says visit the webpage for a cancelled event, even on a ticketing platform" do
      calendar.update_column(:importer_used, "eventbrite") # rubocop:disable Rails/SkipsModelValidations
      event.update!(status: "cancelled")
      expect(button_text).to include(I18n.t("events.show.visit_webpage"))
    end
  end

  describe "GET /events/:id ticket details" do
    let(:calendar) { create(:calendar, organiser: partner) }
    let(:webpage) { "https://example.org/ceilidh" }
    let(:checkout) { "https://tickets.example.org/ceilidh" }
    let(:event) do
      create(:event, organiser: partner, calendar:, address:, dtstart: 1.day.from_now, dtend: 1.day.from_now + 2.hours, publisher_url: webpage)
    end
    let(:book) { I18n.t("events.show.book_tickets") }
    let(:visit) { I18n.t("events.show.visit_webpage") }
    let(:td_site) { create(:site, slug: "td-site", theme: "transdimension").tap { it.neighbourhoods << ward } }

    def fetch(host)
      get event_url(event, host:)
      Nokogiri::HTML(response.body)
    end

    # Each button's words and where it goes, in page order
    def buttons(host)
      fetch(host).css("a[href='#{webpage}'], a[href='#{checkout}']").map { [it.text.strip, it[:href]] }
    end

    def importer(key) = calendar.update_column(:importer_used, key) # rubocop:disable Rails/SkipsModelValidations

    before do
      importer("ical")
      td_site
    end

    { "a core site" => "test-site.lvh.me", "Trans Dimension" => "td-site.lvh.me", "the directory" => "lvh.me" }.each do |name, host|
      context "on #{name}" do
        it "shows an event with no ticket data as before: the webpage button and no price" do
          html = fetch(host)
          expect(buttons(host)).to eq([[visit, webpage]])
          expect(html.css("[data-variant='tickets'], [data-icon-name='ticket']")).to be_empty
        end

        it "books from a separate ticket link and keeps the webpage button" do
          event.update!(ticket_url: checkout)
          expect(buttons(host)).to eq([[book, checkout], [visit, webpage]])
        end

        it "books from the ticket link when there is no webpage" do
          event.update!(ticket_url: checkout, publisher_url: nil)
          expect(buttons(host)).to eq([[book, checkout]])
        end

        it "keeps Book tickets on a ticketing platform's webpage with no ticket link" do
          importer("eventbrite")
          expect(buttons(host)).to eq([[book, webpage]])
        end

        it "only links the webpage, in its own words, once sold out" do
          importer("eventbrite")
          event.update!(ticket_url: checkout, sold_out: true)
          expect(buttons(host)).to eq([[visit, webpage]])
        end

        it "links the ticket page in the webpage's words when sold out with no webpage" do
          event.update!(ticket_url: checkout, publisher_url: nil, sold_out: true)
          expect(buttons(host)).to eq([[visit, checkout]])
        end

        it "says a sold-out event's price and that it's sold out" do
          event.update!(price_from: 7.5, price_currency: "GBP", sold_out: true)
          expect(fetch(host).text).to include("From £7.50, sold out")
        end

        it "says Free for a free event" do
          event.update!(price_from: 0)
          expect(fetch(host).at_css("[data-icon-name='ticket']").parent.text.strip).to eq(I18n.t("events.tickets.free"))
        end

        it "shows nothing for an unknown sold-out state" do
          event.update!(price_from: 5, price_currency: "GBP", sold_out: nil)
          html = fetch(host)
          expect(html.at_css("[data-icon-name='ticket']").parent.text.strip).to eq("From £5")
          expect(html.text).not_to include(I18n.t("events.tickets.sold_out"))
        end
      end
    end

    it "puts the price on the details line of a site's event page" do
      event.update!(price_from: 5, price_currency: "GBP")
      expect(fetch("test-site.lvh.me").at_css("[data-scope='event'][data-part='detail'][data-variant='tickets']").text.strip).to eq("From £5")
    end

    it "labels the event's row in the events listing" do
      event.update!(price_from: 5, price_currency: "GBP", sold_out: true)
      get events_url(host: "test-site.lvh.me")
      expect(Nokogiri::HTML(response.body).at_css("[data-variant='tickets']").text.strip).to eq(I18n.t("events.tickets.sold_out"))
    end
  end

  describe "GET /events/:id show content" do
    let(:event) do
      create(:event,
             organiser: partner,
             summary: "Community Workshop",
             dtstart: 1.day.from_now,
             dtend: 1.day.from_now + 2.hours,
             address:)
    end

    it "shows event in hero section" do
      get event_url(event, host: "#{site.slug}.lvh.me")
      expect(response).to be_successful
      expect(response.body).to include("Community Workshop")
    end

    # h2, not h3: these are the first headings under the page h1, so an h3
    # here skips a level and axe reports heading-order.
    it "shows contact information section with consistent heading level" do
      get event_url(event, host: "#{site.slug}.lvh.me")
      expect(response.body).to include("Get in touch")
      expect(response.body).to match(%r{<h2[^>]*>Get in touch</h2>})
      expect(Nokogiri::HTML(response.body).at_css('[data-scope="event-details"][data-part="contact"] a[href^="/partners/"]')).to be_nil
    end

    it "shows event location with consistent heading level" do
      get event_url(event, host: "#{site.slug}.lvh.me")
      expect(response.body).to include("Event location")
      expect(response.body).to match(%r{<h2[^>]*>Event location</h2>})
    end

    it "includes Event JSON-LD structured data" do
      get event_url(event, host: "#{site.slug}.lvh.me")
      json_ld_blocks = response.body.scan(%r{<script type="application/ld\+json">(.+?)</script>}m)
      event_ld = json_ld_blocks.map { |m| JSON.parse(m[0]) }.find { |d| d["@type"] == "Event" }

      expect(event_ld).to be_present
      expect(event_ld["name"]).to eq("Community Workshop")
      expect(event_ld["startDate"]).to match(/^\d{4}-\d{2}-\d{2}T/)
    end

    context "when the event is cancelled" do
      before { event.update!(status: "cancelled") }

      it "says so above the details and marks it cancelled in the JSON-LD" do
        get event_url(event, host: "#{site.slug}.lvh.me")
        expect(response.body).to include(I18n.t("events.show.status_notice.cancelled"))
        expect(Nokogiri::HTML(response.body).at_css("h1")[:class]).to include("line-through")
        expect(Nokogiri::HTML(response.body).css(".line-through time.dt-start")).to be_present

        json_ld_blocks = response.body.scan(%r{<script type="application/ld\+json">(.+?)</script>}m)
        event_ld = json_ld_blocks.map { |m| JSON.parse(m[0]) }.find { |d| d["@type"] == "Event" }
        expect(event_ld["eventStatus"]).to eq("https://schema.org/EventCancelled")
      end

      it "marks it cancelled in the iCal feed" do
        get event_url(event, host: "#{site.slug}.lvh.me", format: :ics)
        expect(response.body).to include("STATUS:CANCELLED")
      end

      it "keeps it in the events list, labelled" do
        get events_url(host: "#{site.slug}.lvh.me")
        expect(Nokogiri::HTML(response.body).at_css("[data-scope='event-status'][data-variant='cancelled']")).to be_present
        expect(response.body).to include("Community Workshop")
      end
    end

    it "gives an event that is going ahead no status in the iCal feed" do
      get event_url(event, host: "#{site.slug}.lvh.me", format: :ics)
      expect(response.body).not_to include("STATUS:")
    end

    it "includes site-level WebSite JSON-LD" do
      get event_url(event, host: "#{site.slug}.lvh.me")
      json_ld_blocks = response.body.scan(%r{<script type="application/ld\+json">(.+?)</script>}m)
      website_ld = json_ld_blocks.map { |m| JSON.parse(m[0]) }.find { |d| d["@type"] == "WebSite" }

      expect(website_ld).to be_present
      expect(website_ld["name"]).to eq(site.name)
    end

    it "wraps event in h-event microformat" do
      get event_url(event, host: "#{site.slug}.lvh.me")
      expect(response.body).to match(/class="[^"]*h-event[^"]*"/)
      expect(response.body).to include('class="dt-start"')
    end
  end

  describe "GET /events/:id with bad ID" do
    it "returns not found for non-existent event" do
      get event_url(99_999, host: "lvh.me")
      expect(response).to have_http_status(:not_found)
      expect(response.body).to include(I18n.t("shared.resource_not_found.title"))
    end
  end

  describe "directory events" do
    it "serves directory events page on base domain" do
      get events_url(host: "lvh.me")
      expect(response).to be_successful
    end

    it "shows the total result count when events are paginated" do
      create_list(:event, 41,
                  organiser: partner,
                  dtstart: 1.day.from_now,
                  dtend: 1.day.from_now + 2.hours,
                  address:)

      get events_url(host: "lvh.me", params: { period: "future" })

      expect(response).to be_successful
      expect(response.body).to include(I18n.t("directory.events.index.results.count", count: 41, period: ""))
    end

    it "serves event page on base domain" do
      event = create(:event, organiser: partner, dtstart: 1.day.from_now, address:)
      get event_url(event, host: "lvh.me")
      expect(response).to be_successful
    end

    it "shows the event date and time in the hero (issue: apex dropped when)" do
      event = create(:event,
                     organiser: partner,
                     dtstart: 1.day.from_now.change(hour: 16, min: 0),
                     dtend: 1.day.from_now.change(hour: 17, min: 0),
                     address:)
      get event_url(event, host: "lvh.me")
      expect(response).to be_successful

      # Assert on the visible hero, not the og_title <meta>/<title> which also
      # carries the date/time — those masked the missing on-page "when".
      # Date and time render as hero chips per the directory design handoff.
      hero = Nokogiri::HTML(response.body).at_css("section.bg-foreground")
      expect(hero).to be_present
      expect(hero.text).to include(event.dtstart.strftime("%a %-e %b"))
      expect(hero.text).to include("16:00 – 17:00")
    end

    it "shows the event information card with date, time and neighbourhood" do
      event = create(:event,
                     organiser: partner,
                     dtstart: 1.day.from_now.change(hour: 16, min: 0),
                     dtend: 1.day.from_now.change(hour: 17, min: 0),
                     address:)
      get event_url(event, host: "lvh.me")
      expect(response.body).to include("Event information")
      expect(response.body).to include(event.dtstart.strftime("%a %-e %b %Y"))
      expect(response.body).to include(ward.shortname)
    end

    it "shows the venue in the event information card, linked to the venue partner" do
      venue = create(:partner, name: "The Venue", address:)
      event = create(:event, organiser: partner, place: venue, dtstart: 1.day.from_now, address:)
      get event_url(event, host: "lvh.me")

      info = Nokogiri::HTML(response.body).css(".rounded-card").find { |c| c.text.include?("Event information") }
      expect(info).to be_present
      venue_link = info.at_css(%(a[href="#{partner_path(venue)}"]))
      expect(venue_link).to be_present
      expect(venue_link.text).to include("The Venue")
    end

    it "shows the organised-by card with a link to the organiser" do
      event = create(:event, organiser: partner, dtstart: 1.day.from_now, address:)
      get event_url(event, host: "lvh.me")
      expect(response.body).to include("Organised by")
      expect(response.body).to include(partner_path(partner))
    end

    it "still titles the organiser card when the organiser has no contact details" do
      organiser = create(:partner, name: "Contactless Org", address:,
                                   public_email: nil, public_phone: nil, url: nil,
                                   social_links: [])
      event = create(:event, organiser:, dtstart: 1.day.from_now, address:)
      get event_url(event, host: "lvh.me")
      expect(response).to be_successful
      expect(response.body).to include("Organised by")
      expect(response.body).to include("Contactless Org")
    end

    it "shows the share card with the canonical URL and iCal link" do
      event = create(:event, organiser: partner, dtstart: 1.day.from_now, address:)
      get event_url(event, host: "lvh.me")
      expect(response.body).to include("placecal.org/events/#{event.id}")
      expect(response.body).to include("Subscribe via iCal")
    end

    it "shows other upcoming events from the same organiser" do
      event = create(:event, organiser: partner, dtstart: 1.day.from_now, address:)
      other = create(:event,
                     organiser: partner,
                     summary: "Another Organiser Event",
                     dtstart: 3.days.from_now,
                     address:)
      get event_url(event, host: "lvh.me")
      expect(response.body).to include("Another Organiser Event")
      expect(response.body).to include(event_path(other))
    end
  end

  describe "region filter" do
    let(:region_site) { create(:site, slug: "regions") }
    let(:region_ward) { create(:riverside_ward) }
    let(:north_tag) { create(:partnership, name: "North") }
    let(:south_tag) { create(:partnership, name: "South") }
    let(:north_partner) { create(:partner, name: "North Partner", address: create(:address, neighbourhood: region_ward)) }
    let(:south_partner) { create(:partner, name: "South Partner", address: create(:address, neighbourhood: region_ward)) }

    before do
      region_site.neighbourhoods << region_ward
      region_site.tags << north_tag
      north_partner.tags << north_tag
      create(:future_event, organiser: north_partner, summary: "Northern Social")
    end

    context "with the iCal feed" do
      let(:host) { "regions.lvh.me" }

      before do
        region_site.tags << south_tag
        south_partner.tags << south_tag
        create(:future_event, organiser: south_partner, summary: "Southern Social")
      end

      it "only has the selected region's events" do
        get events_url(host:, format: :ics, region: north_tag.slug)

        expect(response.body).to include("Northern Social")
        expect(response.body).not_to include("Southern Social")
      end

      it "has every region's events when none is selected" do
        get events_url(host:, format: :ics)

        expect(response.body).to include("Northern Social", "Southern Social")
      end

      it "does not reuse one region's feed for another" do
        get events_url(host:, format: :ics, region: north_tag.slug)
        get events_url(host:, format: :ics, region: south_tag.slug), headers: { "If-None-Match" => response.headers["ETag"] }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Southern Social")
      end

      it "subscribes to the region on screen" do
        get events_url(host:, region: north_tag.slug)

        expect(response.body).to match(%r{href="webcal://#{host}[^"]*/events\.ics\?region=#{north_tag.slug}"})
      end
    end

    context "when the site has one partnership tag" do
      it "does not show the region control" do
        get events_url(host: "regions.lvh.me")

        expect(response).to be_successful
        expect(response.body).not_to include('data-scope="region-filter"')
      end
    end

    context "when the site has two partnership tags" do
      before do
        region_site.tags << south_tag
        south_partner.tags << south_tag
        create(:future_event, organiser: south_partner, summary: "Southern Social")
      end

      it "shows the region control" do
        get events_url(host: "regions.lvh.me")

        expect(response.body).to include('data-scope="region-filter"')
        expect(response.body).to include("North")
      end

      it "filters events to the selected region" do
        get events_url(host: "regions.lvh.me", region: north_tag.slug)

        expect(response.body).to include("Northern Social")
        expect(response.body).not_to include("Southern Social")
      end

      it "shows every event when no region is selected" do
        get events_url(host: "regions.lvh.me")

        expect(response.body).to include("Northern Social")
        expect(response.body).to include("Southern Social")
      end

      it "ignores an unknown region slug" do
        get events_url(host: "regions.lvh.me", region: "nowhere")

        expect(response).to be_successful
        expect(response.body).to include("Northern Social")
        expect(response.body).to include("Southern Social")
      end

      it "auto-selects the period from the selected region, not the whole site" do
        # The site as a whole is busy enough to be forced into the day view,
        # while the northern region has a single event three weeks out (#3368 D7).
        25.times { |n| create(:event, organiser: south_partner, dtstart: (n % 6).days.from_now.at_noon, summary: "Busy South #{n}") }
        create(:event, organiser: north_partner, dtstart: 20.days.from_now.at_noon, summary: "Distant Northern Social")

        get events_url(host: "regions.lvh.me", region: north_tag.slug)

        expect(response).to be_successful
        expect(response.body).to include("Distant Northern Social")
      end

      # events_default_period: a theme pins the default the density heuristic
      # would otherwise choose (the flat upcoming list the Trans Dimension
      # design draws).
      it "lets a theme pin the default period to the whole upcoming list", :theme_registry do
        25.times { |n| create(:event, organiser: south_partner, dtstart: (n % 6).days.from_now.at_noon, summary: "Busy South #{n}") }
        create(:event, organiser: north_partner, dtstart: 20.days.from_now.at_noon, summary: "Distant Northern Social")
        PlaceCal::Extensions.register_theme(:flat_list_fixture) { |theme| theme.events_default_period :future }
        region_site.update!(theme: "flat_list_fixture")

        get events_url(host: "regions.lvh.me")

        expect(response).to be_successful
        expect(response.body).to include("Distant Northern Social")
        expect(response.body).to include("Busy South 5")
      end

      it "carries the region on the site navigation links" do
        get events_url(host: "regions.lvh.me", region: north_tag.slug)

        expect(response.body).to include(%(href="/?region=#{north_tag.slug}"))
        expect(response.body).to include(%(href="/events?region=#{north_tag.slug}"))
        expect(response.body).to include(%(href="/partners?region=#{north_tag.slug}"))
      end
    end
  end

  describe "neighbourhood filter" do
    let(:district) { create(:neighbourhood, name: "Filter District", unit: "district") }
    let(:filter_site) { create(:site, slug: "wards") }

    before do
      create(:sites_neighbourhood, site: filter_site, neighbourhood: district)
      %w[Hillcrest Valleyview].each do |name|
        ward = create(:neighbourhood, name:, unit: "ward", parent: district)
        address = create(:address, neighbourhood: ward)
        organiser = create(:partner, address:)
        organiser.service_areas << create(:service_area, neighbourhood: ward)
        create(:future_event, organiser:, address:)
      end
    end

    it "shows the filter when events span two neighbourhoods" do
      get events_url(host: "wards.lvh.me", period: "future")

      expect(response.body).to include('data-scope="filter" data-part="group" data-variant="neighbourhood"')
    end

    it "is left out when the theme turns it off", :theme_registry do
      PlaceCal::Extensions.register_theme(:no_ward_filter_fixture) { |theme| theme.event_neighbourhood_filter false }
      filter_site.update!(theme: "no_ward_filter_fixture")

      get events_url(host: "wards.lvh.me", period: "future")

      expect(response).to be_successful
      expect(response.body).not_to include('data-scope="filter" data-part="group" data-variant="neighbourhood"')
    end
  end
end
