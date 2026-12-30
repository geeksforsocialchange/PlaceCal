# frozen_string_literal: true

# Builds an iCalendar event from a PlaceCal event record.
class IcalEventBuilder
  ICAL_STATUSES = { 'cancelled' => 'CANCELLED', 'postponed' => 'TENTATIVE' }.freeze

  class << self
    def call(source, site_url)
      event_url = "#{site_url}/events/#{source.to_param}"
      event = Icalendar::Event.new
      # Imported recurring occurrences share a source UID, but are exported as separate events.
      event.uid = "event-#{source.id}@placecal.org"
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

    private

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
  end
end
