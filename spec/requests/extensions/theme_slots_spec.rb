# frozen_string_literal: true

require "rails_helper"

# Every theme slot core exposes (#3368 D1, D3, D19, D22), proved once against
# the fixture engine. Core's job here is the mechanism: a registered slot
# reaches the rendered page, and a core theme renders none of it. What a slot
# looks like with real content belongs to the theme repo.
RSpec.describe "Theme slots", type: :request do
  let(:ward) { create(:riverside_ward) }

  # One themed site and one core site, shared by every example in the file.
  let!(:themed_site) { site_on("example_theme", "themed") }
  let!(:core_site) { site_on("pink", "plain") }

  # Built only by the examples that assert an event's date formats.
  let(:event) do
    organiser = create(:riverside_partner, address: create(:riverside_address, neighbourhood: ward))
    create(:event, organiser:, address: nil,
                   dtstart: Time.zone.local(2022, 11, 9, 10), dtend: Time.zone.local(2022, 11, 9, 11))
  end

  def site_on(theme, slug)
    site = create(:site, slug:, theme:)
    site.neighbourhoods << ward
    site
  end

  def head_html
    response.body[%r{<head>.*?</head>}m]
  end

  it "renders the theme's homepage view and links its stylesheet" do
    get "http://themed.lvh.me"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Example theme fixture homepage")
    expect(response.body).to include(themed_site.name)
    expect(response.body).to match(%r{/assets/example_theme/theme-[0-9a-f]+\.css})
  end

  it "renders the theme's head component inside <head>, after the stylesheet chain" do
    get "http://themed.lvh.me"

    head = head_html
    expect(head).to match(%r{<link rel="stylesheet" href="/assets/example_theme/theme-[0-9a-f]+\.css" data-example-theme="head">})
    expect(response.body).not_to include("data-theme=")
    expect(head.index("data-example-theme")).to be > head.index("/assets/public_tailwind-")
  end

  # theme.font_stylesheet: the preconnects, the preload and the stylesheet link
  # a hosted webfont wants, which is all most themes needed a head component
  # for.
  it "links the theme's font stylesheet, its preload and its preconnects" do
    get "http://themed.lvh.me"

    head = head_html
    expect(head).to include('<link rel="preconnect" href="https://fonts.example.org" crossorigin>')
    expect(head).to include('<link rel="preconnect" href="https://f.example.net" crossorigin>')
    expect(head).to include('<link rel="preload" as="style" href="https://fonts.example.org/fixture.css">')
    expect(head).to include(%(<link rel="stylesheet" href="https://fonts.example.org/fixture.css" media="print" onload="this.media='all'">))
    expect(head).to include('<noscript><link rel="stylesheet" href="https://fonts.example.org/fixture.css"></noscript>')
    expect(head.index("preconnect")).to be < head.index('rel="preload"')
  end

  it "preloads core's fonts only for a theme without its own webfont" do
    get "http://themed.lvh.me"
    expect(head_html).not_to match(/rawline|Trocchi/)

    get "http://plain.lvh.me"
    expect(head_html).to match(%r{<link rel="preload" href="/assets/rawline/rawline-500-[0-9a-f]+\.woff2" as="font"})
    expect(head_html).to match(%r{<link rel="preload" href="/assets/trocchi/Trocchi-Regular-[0-9a-f]+\.woff2" as="font"})
  end

  it "links the theme's icons and theme-color in place of core's" do
    get "http://themed.lvh.me"

    head = head_html
    expect(head).to match(%r{<link rel="icon" type="image/png" sizes="32x32" href="http://themed\.lvh\.me/assets/example_theme/icons/favicon-32x32-[0-9a-f]+\.png">})
    expect(head).to match(%r{<link rel="icon" type="image/png" sizes="16x16" href="[^"]*favicon-16x16-[0-9a-f]+\.png">})
    expect(head).to match(/<link rel="apple-touch-icon" sizes="180x180" href="[^"]*apple-touch-icon-[0-9a-f]+\.png">/)
    expect(head).to match(/<link rel="mask-icon" href="[^"]*mask-icon-[0-9a-f]+\.svg" color="#FF7AA7">/)
    expect(head).to include('<meta name="theme-color" content="#ff7aa7">')
    expect(head).not_to match(%r{href="[^"]*/assets/favicon-[0-9a-f]+\.png"})
  end

  it "uses the theme's static Open Graph image" do
    get "http://themed.lvh.me"

    head = head_html
    expect(head).to match(%r{<meta property="og:image" content="[^"]*/assets/example_theme/icons/og-[0-9a-f]+\.png">})
    expect(head).to include('<meta property="og:image:width" content="1200">')
    expect(head).to include('<meta property="og:image:height" content="675">')
    expect(head).to match(/<meta property="og:image:alt" content="#{Regexp.escape(themed_site.name)}[^"]*">/)
  end

  it "uses a theme's share image on partner and event pages, and generated cards otherwise" do
    theme_image = %r{<meta property="og:image" content="[^"]*/assets/example_theme/}

    ["/events/#{event.to_param}", "/partners/#{event.organiser.slug}"].each do |path|
      get "http://themed.lvh.me#{path}"
      expect(head_html).to match(theme_image)

      get "http://plain.lvh.me#{path}"
      expect(head_html).to include("#{path}/opengraph.png")
    end
  end

  it "builds the web manifest from the theme's icons and colours" do
    get "http://themed.lvh.me/manifest.webmanifest"

    manifest = JSON.parse(response.body)
    icons = manifest["icons"]
    expect(icons.map { |i| i["sizes"] }).to eq(%w[192x192 512x512])
    expect(icons[0]["src"]).to match(%r{/assets/example_theme/icons/icon-192-[0-9a-f]+\.png})
    expect(icons[1]["src"]).to match(%r{/assets/example_theme/icons/icon-512-[0-9a-f]+\.png})
    expect(icons.map { |i| i["type"] }).to all(eq("image/png"))
    expect(manifest["background_color"]).to eq("#040f39")
    expect(manifest["theme_color"]).to eq("#ff7aa7")
  end

  it "renders the theme's footer instead of core's" do
    get "http://themed.lvh.me/events"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('data-example-theme="footer"')
    expect(response.body).not_to include('id="footer-nav-heading"')
  end

  it "renders the theme's hero standfirst" do
    get "http://themed.lvh.me/events"

    expect(response.body).to include("Fixture standfirst for events")

    get "http://themed.lvh.me/partners"
    expect(Nokogiri::HTML(response.body).at_css('[data-scope="hero"][data-part="standfirst-detail"]')&.text).to eq("Fixture detail for partners")
  end

  it "renders the theme's list headings on the index pages" do
    get "http://themed.lvh.me/events"
    expect(response.body).to include('data-part="list-heading">Fixture events list heading</h2>')

    get "http://themed.lvh.me/partners"
    expect(response.body).to include('data-part="list-heading">Fixture partners list heading</h2>')
  end

  it "renders the theme's nav call to action and menu label" do
    get "http://themed.lvh.me/events"

    expect(response.body).to include('href="https://example.org/donate"')
    expect(response.body).to include("Donate to the fixture")
    expect(Nokogiri::HTML(response.body).at_css("[data-scope='navigation'][data-part='toggle-label']").text).to eq("Menu")
  end

  it "opens an off-site call to action in a new tab" do
    get "http://themed.lvh.me/events"

    cta = Nokogiri::HTML(response.body).at_css("[data-scope='navigation'][data-part='cta'] a")
    expect(cta["target"]).to eq("_blank")
    expect(cta["rel"]).to eq("noopener")
  end

  # A CTA pointing at a page of this site is an ordinary nav link.
  it "keeps an on-site call to action in the same tab", :theme_registry do
    PlaceCal::Extensions.register_theme(:homely) do |theme|
      theme.nav_cta "example_theme.nav.donate", "/proof"
    end
    site_on("homely", "homely")

    get "http://homely.lvh.me/events"

    cta = Nokogiri::HTML(response.body).at_css("[data-scope='navigation'][data-part='cta'] a")
    expect(cta["href"]).to eq("/proof")
    expect(cta["target"]).to be_nil
    expect(cta["rel"]).to be_nil
  end

  # The visible "Menu" label is a theme opt-in; the accessible name is not.
  it "names the menu toggle even on a site whose theme does not label it" do
    get "http://plain.lvh.me/events"

    toggle = Nokogiri::HTML(response.body).at_css("button[data-scope='navigation'][data-part='toggle']")
    expect(toggle["aria-label"]).to eq(I18n.t("navigation.menu"))
    expect(toggle.at_css("[data-part='toggle-label']")).to be_nil
  end

  it "renders the day strip in place of the date picker, linking dated event URLs" do
    get "http://themed.lvh.me/events"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('data-part="day-strip"')
    expect(response.body).to include("All upcoming")
    expect(response.body).to include("Tomorrow")
    expect(response.body).not_to include("Go to date")

    today = Time.zone.today
    expect(response.body).to include("/events/#{today.year}/#{today.month}/#{today.day}?period=day#paginator")
    expect(response.body).to include("/events?period=future#paginator")
  end

  it "keeps the selected region on the day strip links" do
    themed_site.tags << create(:partnership, name: "North")
    south = create(:partnership, name: "South")
    themed_site.tags << south

    get "http://themed.lvh.me/events?region=#{south.slug}"

    today = Time.zone.today
    expect(response).to have_http_status(:ok)
    hrefs = Nokogiri::HTML(response.body).css("[data-part='day-strip'] a").map { it["href"] }
    expect(hrefs).to include(
      "/events/#{today.year}/#{today.month}/#{today.day}?period=day&region=#{south.slug}#paginator",
      "/events?period=future&region=#{south.slug}#paginator"
    )
  end

  it "applies the theme's event card date format and organiser prefix" do
    event
    get "http://themed.lvh.me/events?period=future"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("09 Nov")
    expect(Nokogiri::HTML(response.body).at_css('[data-scope="event"][data-part="organiser-prefix"]')&.text).to eq("by ")
    expect(response.body).to include("Thu 10 Nov")
  end

  it "renders the theme's section name and ordinal page date on a show page" do
    get "http://themed.lvh.me/events/#{event.id}"

    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).at_css('[data-scope="hero"][data-part="kicker"]')&.text).to eq("Fixture events section")
    expect(response.body).to include("9th November 2022")
  end

  # The theme's registered page (theme.page): served at its slug, listed in the
  # derived nav under its locale label, and listed in the site's sitemap.
  it "serves the theme's page, links it in the nav and lists it in the sitemap" do
    get "http://themed.lvh.me/proof"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Example theme fixture proof page")
    expect(response.body).to include(themed_site.name)

    nav_labels = Nokogiri::HTML(response.body).css("nav[data-scope='navigation'][data-part='menu'] ul li a").map { |a| a.text.strip }
    expect(nav_labels).to include(I18n.t("example_theme.nav.proof"))
    expect(response.body).to include('href="/proof"')

    get "http://themed.lvh.me/sitemap/pages.xml"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("<loc>#{themed_site.canonical_url}/proof</loc>")
  end

  # One negative for every slot at once: this catches a slot leaking onto core
  # sites regardless of which slot it is.
  it "renders none of the theme slots on a core site" do
    aggregate_failures "homepage and head" do
      get "http://plain.lvh.me"
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Example theme fixture homepage")
      expect(response.body).to include(core_site.description)

      head = head_html
      expect(head).not_to include("data-example-theme")
      expect(head).not_to include("fonts.example.org")
      expect(head).not_to include("example_theme/icons")
      expect(head).not_to include("mask-icon")
      expect(head).to match(%r{<link rel="icon" type="image/png" href="[^"]*/assets/favicon-[0-9a-f]+\.png">})
      expect(head).to match(%r{<link rel="apple-touch-icon" href="[^"]*/assets/apple-touch-icon-[0-9a-f]+\.png">})
      expect(head).to include('<meta property="og:image:height" content="630">')
      chain = head.scan(%r{/assets/([a-z_/]+)-[0-9a-f]+\.css}).flatten
      expect(chain).to eq(%w[public_tailwind])
      expect(response.body).to include('<html lang="en" data-theme="pink">')
    end

    aggregate_failures "index chrome" do
      event
      get "http://plain.lvh.me/events?period=future"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('id="footer-nav-heading"')
      expect(response.body).not_to include('data-example-theme="footer"')
      expect(response.body).not_to include('data-part="standfirst"')
      expect(response.body).not_to include('data-part="list-heading"')
      expect(response.body).not_to include('data-part="cta"')
      expect(response.body).not_to include('data-part="toggle-label"')
      expect(response.body).to include("Go to date")
      expect(response.body).not_to include('data-part="day-strip"')
      date = Nokogiri::HTML(response.body).at_css("[data-scope='event-row'][data-part='date']")
      expect([date.at_css("[data-part='day']").text, date.at_css("[data-part='month']").text]).to eq(%w[9 Nov])
      expect(response.body).not_to include('data-part="organiser-prefix"')
    end

    aggregate_failures "show page and partners" do
      get "http://plain.lvh.me/events/#{event.id}"
      expect(response.body).not_to include('data-part="kicker"')
      expect(response.body).to include(" 9 Nov")

      # Core sites carry their own partners heading (the outline would skip a
      # level without it); what must not leak is the fixture theme's wording.
      get "http://plain.lvh.me/partners"
      expect(response.body).to include('data-part="list-heading">All partners</h2>')
      expect(response.body).not_to include("Fixture partners list heading")
    end

    aggregate_failures "theme page" do
      get "http://plain.lvh.me/proof"
      expect(response).to have_http_status(:not_found)
    end
  end
end

# A theme whose own footer carries the Join link turns the nav one off
# (PlaceCal::Theme#nav_join, SiteNavigation#join_navigation). The fixture
# engine leaves nav_join at its default, so this needs its own registration.
RSpec.describe "Theme nav_join", :theme_registry, type: :request do
  let(:ward) { create(:riverside_ward) }

  def site_on(theme, slug)
    site = create(:site, slug:, theme:,
                         contact_email: "hello@example.org")
    site.neighbourhoods << ward
    site
  end

  def header_of(body)
    body[%r{<header.*?</header>}m].to_s
  end

  it "renders no Join link in the header nav for a theme that opts out" do
    PlaceCal::Extensions.register_theme(:no_join_theme) { |theme| theme.nav_join false }
    site_on("no_join_theme", "nojoin")

    get "http://nojoin.lvh.me/events"

    expect(response).to have_http_status(:ok)
    expect(header_of(response.body)).not_to include(I18n.t("navigation.site.join"))
    expect(header_of(response.body)).not_to include('href="/get-in-touch"')
  end

  it "renders it for a core theme on a site that takes enquiries" do
    site_on("pink", "plain")

    get "http://plain.lvh.me/events"

    expect(response).to have_http_status(:ok)
    expect(header_of(response.body)).to include(I18n.t("navigation.site.join"))
    expect(header_of(response.body)).to include('href="/get-in-touch"')
  end
end
