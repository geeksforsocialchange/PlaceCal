# frozen_string_literal: true

# Serving event data as downloadable feeds: building iCal calendars and
# tracking iCal/CSV downloads in AppSignal and Matomo.
module EventFeeds
  extend ActiveSupport::Concern

  ICAL_STATUSES = { 'cancelled' => 'CANCELLED', 'postponed' => 'TENTATIVE' }.freeze

  private

  # A feed is a download, not a page to list in search results. Checks what was served, as crawlers send Accept: */*.
  def noindex_feeds
    response.headers['X-Robots-Tag'] = 'noindex' if response.media_type && response.media_type != 'text/html'
  end

  # Create a calendar from array of events
  def create_calendar(events, title = nil)
    cal = Icalendar::Calendar.new
    cal.x_wr_calname = title || 'PlaceCal'
    site_url = current_site&.canonical_url || 'https://placecal.org'
    events.each do |event|
      ical = create_ical_event(event, site_url)
      cal.add_event(ical)
    end
    cal
  end

  # A feed's iCal text, from each event's cached VEVENT so a rebuild only renders the events that changed
  def ical_text(events, title = nil)
    cal = Icalendar::Calendar.new
    cal.x_wr_calname = title || 'PlaceCal'
    cal.publish
    shell = cal.to_ical
    site_url = current_site&.canonical_url || 'https://placecal.org'
    by_key = events.index_by { |event| ical_event_key(event, site_url) }
    return shell if by_key.empty?

    fragments = Rails.cache.fetch_multi(*by_key.keys, expires_in: 1.day) { |key| create_ical_event(by_key[key], site_url).to_ical }
    "#{shell.delete_suffix("END:VCALENDAR\r\n")}#{fragments.values.join}END:VCALENDAR\r\n"
  end

  # Addresses have no updated_at, so the date caps how long an edited address can stay stale
  def ical_event_key(event, site_url)
    ['ical_event', event.cache_key_with_version, event.place&.cache_key_with_version,
     event.organiser&.cache_key_with_version, site_url, Date.current]
  end

  # Convert an event object into an ics listing

  def create_ical_event(source, site_url)
    event_url = "#{site_url}/events/#{source.to_param}"
    event = Icalendar::Event.new
    # Imported recurring occurrences share a source UID, but are exported as separate events.
    event.uid = "event-#{source.to_param}@placecal.org"
    event.dtstart = source.dtstart
    event.dtend = source.dtend
    event.summary = source.summary
    event.description = "#{unescape_ical_text(source.description)}\n\n#{event_url}"
    event.url = event_url
    event.location = source.location
    # iCal has no postponed status; TENTATIVE says the date isn't certain
    event.status = ICAL_STATUSES[source.status] if ICAL_STATUSES.key?(source.status)
    event
  end

  # Unescape iCal escape sequences stored in the DB from source calendar imports.
  #
  # We do this ourselves rather than using icalendar gem's Text unescaping because:
  # 1. The gem only handles standard RFC 5545 escapes (\n \, \; \\), not non-standard
  #    \' and \" that some source calendars produce
  # 2. Simpler to have one function that handles everything than split responsibility
  #
  # Order matters: unescape \\ last so we don't clobber other sequences.
  def unescape_ical_text(text)
    return '' if text.blank?

    text.gsub('\\n', "\n")
        .gsub('\\,', ',')
        .gsub('\\;', ';')
        .gsub("\\'", "'")
        .gsub('\\"', '"')
        .gsub('\\\\', '\\')
  end

  # Track iCal feed downloads in AppSignal and Matomo.
  # Sets a distinct AppSignal action name and sends a server-side hit to
  # Matomo (iCal clients don't execute JavaScript, so the JS tracker never
  # sees these requests).
  def track_ical_download
    track_file_download('ical_feed')
  end

  # Track CSV event exports (see EventsCsv) the same way.
  def track_csv_download
    track_file_download('csv_export')
  end

  def track_file_download(action)
    Appsignal::Transaction.current.set_action("#{self.class.name}##{action}")

    return unless Rails.env.production?

    token = ENV.fetch('MATOMO_TOKEN_AUTH', nil)
    return if token.blank?

    # Request state is read before the thread spawns: the request object is
    # not safe to touch once the response is sent. cip/ua are only honoured
    # with a valid token_auth, else every download records as the app server.
    params = { idsite: '1', rec: '1', apiv: '1', token_auth: token,
               url: request.original_url, download: request.original_url,
               ua: request.user_agent.to_s, cip: request.remote_ip }
    Thread.new do
      Net::HTTP.post_form(URI('https://stats.gfsc.community/matomo.php'), params)
    rescue StandardError => e
      Rails.logger.warn("Matomo tracking failed: #{e.message}")
    end
  end
end
