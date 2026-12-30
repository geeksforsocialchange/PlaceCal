# frozen_string_literal: true

# == Schema Information
#
# Table name: events
#
#  id                       :bigint           not null, primary key
#  description              :text
#  description_html         :string
#  dtend                    :datetime
#  dtstart                  :datetime         not null
#  footer                   :text
#  image                    :string
#  image_source_url         :string
#  is_active                :boolean          default(TRUE), not null
#  price_currency           :string
#  price_from               :decimal(10, 2)
#  publisher_url            :string
#  raw_location_from_source :text
#  rrule                    :jsonb
#  sold_out                 :boolean
#  source_categories        :jsonb
#  source_organiser         :string
#  status                   :string           default("scheduled"), not null
#  summary                  :text             not null
#  summary_html             :string
#  ticket_url               :string
#  uid                      :string
#  created_at               :datetime         not null
#  updated_at               :datetime         not null
#  address_id               :bigint
#  calendar_id              :bigint
#  online_address_id        :bigint
#  organiser_id             :bigint           not null
#  place_id                 :bigint
#
# Indexes
#
#  index_events_address_id                   (address_id)
#  index_events_calendar_id_dtstart          (calendar_id,dtstart)
#  index_events_dtstart                      (dtstart)
#  index_events_on_online_address_id         (online_address_id)
#  index_events_on_organiser_id_and_dtstart  (organiser_id,dtstart)
#  index_events_on_place_id                  (place_id)
#  index_events_uid                          (uid)
#  index_events_unique_per_calendar          (calendar_id,uid,dtstart,dtend) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (address_id => addresses.id)
#  fk_rails_...  (calendar_id => calendars.id)
#  fk_rails_...  (online_address_id => online_addresses.id)
#  fk_rails_...  (organiser_id => partners.id)
#  fk_rails_...  (place_id => partners.id)
#
require "rails_helper"

RSpec.describe Event, type: :model do
  describe "associations" do
    # NOTE: organiser association is optional: true but has presence validation
    it { is_expected.to belong_to(:organiser).class_name("Partner").optional(false) }
    it { is_expected.to belong_to(:place).class_name("Partner").optional }
    it { is_expected.to belong_to(:address).optional }
    it { is_expected.to belong_to(:online_address).optional }
    it { is_expected.to belong_to(:calendar).optional }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:summary) }
    it { is_expected.to validate_presence_of(:dtstart) }
    it { is_expected.to validate_presence_of(:organiser) }
    it { is_expected.to validate_numericality_of(:price_from).is_greater_than_or_equal_to(0).allow_nil }
    it { is_expected.to allow_values("GBP", nil).for(:price_currency) }
    it { is_expected.not_to allow_values("gbp", "£", "POUNDS").for(:price_currency) }
  end

  describe "ticket data" do
    it "stores a price in pounds, a currency and an unknown sold-out state by default" do
      event = create(:event, ticket_url: "https://example.com/tickets", price_from: "4.5", price_currency: "GBP")

      expect(event.reload).to have_attributes(ticket_url: "https://example.com/tickets", price_from: BigDecimal("4.50"),
                                              price_currency: "GBP", sold_out: nil)
    end
  end

  describe "paper_trail" do
    it "has paper_trail enabled" do
      expect(described_class.new).to respond_to(:versions)
    end
  end

  describe "factories" do
    it "creates a valid event" do
      event = build(:event)
      expect(event).to be_valid
    end

    it "creates a past event" do
      event = build(:past_event)
      expect(event.dtstart).to be < Time.current
    end

    it "creates a future event" do
      event = build(:future_event)
      expect(event.dtstart).to be > Time.current
    end

    it "creates an online event" do
      event = build(:online_event)
      expect(event.online_address).to be_present
    end

    it "creates a hybrid event" do
      event = build(:hybrid_event)
      expect(event.address).to be_present
      expect(event.online_address).to be_present
    end
  end

  describe "#past?" do
    it "is true once the event is over" do
      event = build(:event, dtstart: 2.days.ago, dtend: 2.days.ago + 1.hour)
      expect(event.past?).to be true
    end

    it "is false for upcoming events" do
      event = build(:event, dtstart: 1.day.from_now, dtend: 1.day.from_now + 1.hour)
      expect(event.past?).to be false
    end

    it "is false for a multi-day event still running" do
      event = build(:event, dtstart: 1.day.ago, dtend: 1.day.from_now)
      expect(event.past?).to be false
    end

    it "falls back to dtstart when dtend is missing" do
      event = build(:event, dtstart: 2.days.ago, dtend: nil)
      expect(event.past?).to be true
    end
  end

  describe "#to_param" do
    it "returns just ID if summary is nil" do
      event = build_stubbed(:event, summary: nil)

      expect(event.id).to be_positive
      expect(event.to_param).to eq(event.id.to_s)
    end

    it "returns just ID if summary is empty" do
      event = build_stubbed(:event, summary: "")

      expect(event.id).to be_positive
      expect(event.to_param).to eq(event.id.to_s)
    end

    it "includes the event id and a parameterized summary" do
      event = build_stubbed(:event, summary: "Community Tea Dance")

      expect(event.id).to be_positive
      expect(event.to_param).to eq("#{event.id}-community-tea-dance")
    end

    it "limits the summary slug to 60 characters" do
      event = build_stubbed(:event, summary: "a" * 61)

      expect(event.id).to be_positive
      expect(event.to_param).to eq("#{event.id}-#{'a' * 60}")
    end

    it "when the summary is longer than 60 characters limits the summary slug to first space after 60th character" do
      event = build_stubbed(:event, summary: "#{'a' * 55} assistant today")

      expect(event.id).to be_positive
      expect(event.to_param).to eq("#{event.id}-#{'a' * 55}-assistant")
    end

    it "strips everything but letters and digits from non-ASCII summary: 🎉🎉日本語の集まり" do
      event = build_stubbed(:event, summary: "🎉🎉日本語の集まり")

      expect(event.id).to be_positive
      expect(event.to_param).to eq(event.id.to_s)
    end

    it "leaves letters and digits in non-ASCII summary: 🎉🎉日本語の集まり morning coffee" do
      event = build_stubbed(:event, summary: "🎉🎉日本語の集まり morning coffee")

      expect(event.id).to be_positive
      expect(event.to_param).to eq("#{event.id}-morning-coffee")
    end
  end

  describe "#time" do
    it "gives the start and end" do
      event = build(:event, dtstart: Time.zone.local(2026, 11, 20, 19, 30), dtend: Time.zone.local(2026, 11, 20, 21, 30))
      expect(event.time).to eq("19:30 – 21:30")
    end

    it "gives only the start when the event ends as it starts, as for a feed with no end time" do
      event = build(:event, dtstart: Time.zone.local(2026, 11, 20, 19, 30), dtend: Time.zone.local(2026, 11, 20, 19, 30))
      expect(event.time).to eq("19:30")
    end
  end

  describe "#og_title" do
    it "includes the organiser when present" do
      event = build(:event, summary: "Tea Dance", organiser: build(:partner, name: "The Powerhouse"))
      expect(event.og_title).to include("Tea Dance")
      expect(event.og_title).to include("@ The Powerhouse")
    end

    it "still returns a title without an organiser" do
      event = build(:event, summary: "Tea Dance", organiser: nil)
      expect(event.og_title).to include("Tea Dance")
    end

    it "puts a single space before a one-digit date" do
      event = build(:event, summary: "Tea Dance", organiser: nil,
                            dtstart: Time.zone.local(2026, 11, 2, 14), dtend: Time.zone.local(2026, 11, 2, 16))
      expect(event.og_title).to eq("Tea Dance, 2 Nov, 14:00 – 16:00")
    end

    it "gives the dates of a long-running event in place of its times" do
      event = build(:event, summary: "Magic Place", organiser: nil,
                            dtstart: Time.zone.local(2026, 11, 28, 10), dtend: Time.zone.local(2027, 1, 18))
      Timecop.travel(Time.zone.local(2026, 11, 1)) { expect(event.og_title).to eq("Magic Place, 28 Nov to 17 Jan 2027") }
    end

    it "leaves out the times of an all-day event" do
      event = build(:event, summary: "Bin collection", organiser: nil,
                            dtstart: Time.zone.local(2026, 11, 2), dtend: Time.zone.local(2026, 11, 3))
      expect(event.og_title).to eq("Bin collection, 2 Nov")
    end
  end

  describe "scopes" do
    let(:partner) { create(:partner) }

    describe ".find_by_day" do
      let!(:event_today) do
        create(:event,
               organiser: partner,
               dtstart: Time.current.beginning_of_day + 10.hours,
               dtend: Time.current.beginning_of_day + 12.hours)
      end
      let!(:event_tomorrow) do
        create(:event,
               organiser: partner,
               dtstart: 1.day.from_now.beginning_of_day + 10.hours,
               dtend: 1.day.from_now.beginning_of_day + 12.hours)
      end

      it "returns events on the specified day" do
        result = described_class.find_by_day(Time.current)
        expect(result).to include(event_today)
        expect(result).not_to include(event_tomorrow)
      end
    end

    describe ".find_by_week" do
      let(:this_week_start) { Time.current.beginning_of_week }
      let!(:event_this_week) do
        create(:event,
               organiser: partner,
               dtstart: this_week_start + 2.days,
               dtend: this_week_start + 2.days + 2.hours)
      end
      let!(:event_next_week) do
        create(:event,
               organiser: partner,
               dtstart: this_week_start + 9.days,
               dtend: this_week_start + 9.days + 2.hours)
      end

      it "returns events in the specified week" do
        result = described_class.find_by_week(Time.current)
        expect(result).to include(event_this_week)
        expect(result).not_to include(event_next_week)
      end
    end

    describe ".find_next_7_days" do
      let(:today) { Time.current.to_date }
      let!(:event_today) do
        create(:event,
               organiser: partner,
               dtstart: today.to_datetime + 10.hours,
               dtend: today.to_datetime + 12.hours)
      end
      let!(:event_in_3_days) do
        create(:event,
               organiser: partner,
               dtstart: (today + 3.days).to_datetime + 10.hours,
               dtend: (today + 3.days).to_datetime + 12.hours)
      end
      let!(:event_in_6_days) do
        create(:event,
               organiser: partner,
               dtstart: (today + 6.days).to_datetime + 10.hours,
               dtend: (today + 6.days).to_datetime + 12.hours)
      end
      let!(:event_in_7_days) do
        create(:event,
               organiser: partner,
               dtstart: (today + 7.days).to_datetime + 10.hours,
               dtend: (today + 7.days).to_datetime + 12.hours)
      end
      let!(:event_yesterday) do
        create(:event,
               organiser: partner,
               dtstart: (today - 1.day).to_datetime + 10.hours,
               dtend: (today - 1.day).to_datetime + 12.hours)
      end

      it "returns events from the specified day through 6 days later" do
        result = described_class.find_next_7_days(today)
        expect(result).to include(event_today)
        expect(result).to include(event_in_3_days)
        expect(result).to include(event_in_6_days)
      end

      it "does not include events on day 7" do
        result = described_class.find_next_7_days(today)
        expect(result).not_to include(event_in_7_days)
      end

      it "does not include events before the specified day" do
        result = described_class.find_next_7_days(today)
        expect(result).not_to include(event_yesterday)
      end

      it "works when starting from a day other than today" do
        result = described_class.find_next_7_days(today + 2.days)
        expect(result).not_to include(event_today)
        expect(result).to include(event_in_3_days)
        expect(result).to include(event_in_6_days)
        expect(result).to include(event_in_7_days) # This is now within the 7 day window
      end
    end

    describe "London day boundaries" do
      let!(:just_after_midnight) do
        create(:event, organiser: partner, dtstart: Time.zone.local(2026, 7, 15, 0, 30))
      end
      let!(:late_previous_night) do
        create(:event, organiser: partner, dtstart: Time.zone.local(2026, 7, 14, 23, 30))
      end
      let(:day) { Date.new(2026, 7, 15) }

      it "puts an event at 00:30 BST on that London day, not the UTC one" do
        expect(described_class.find_by_day(day)).to contain_exactly(just_after_midnight)
        expect(described_class.find_by_day(day - 1)).to contain_exactly(late_previous_night)
      end

      it "starts the 7 day window and the month at London midnight" do
        expect(described_class.find_next_7_days(day)).to contain_exactly(just_after_midnight)
        expect(described_class.for_month(day)).to contain_exactly(just_after_midnight)
      end

      it "starts the week at London midnight on Monday" do
        monday_early = create(:event, organiser: partner, dtstart: Time.zone.local(2026, 7, 13, 0, 30))
        sunday_late = create(:event, organiser: partner, dtstart: Time.zone.local(2026, 7, 12, 23, 30))

        expect(described_class.find_by_week(day)).to include(monday_early)
        expect(described_class.find_by_week(day)).not_to include(sunday_late)
      end
    end

    describe ".future" do
      let!(:past_event) do
        create(:event, organiser: partner, dtstart: 1.day.ago, dtend: 1.day.ago + 2.hours)
      end
      let!(:future_event) do
        create(:event, organiser: partner, dtstart: 1.day.from_now, dtend: 1.day.from_now + 2.hours)
      end

      it "returns only future events" do
        result = described_class.future(Time.current)
        expect(result).to include(future_event)
        expect(result).not_to include(past_event)
      end
    end

    describe ".ical_feed" do
      it "includes an upcoming event with no end time" do
        open_ended = create(:event, organiser: partner, dtstart: 2.days.from_now, dtend: nil)
        expect(described_class.ical_feed).to include(open_ended)
      end

      it "covers events starting from a week ago to six months ahead" do
        inside = create(:event, organiser: partner, dtstart: 6.days.ago, dtend: nil)
        too_old = create(:event, organiser: partner, dtstart: 8.days.ago, dtend: nil)
        too_far = create(:event, organiser: partner, dtstart: 7.months.from_now, dtend: nil)

        expect(described_class.ical_feed).to include(inside)
        expect(described_class.ical_feed).not_to include(too_old, too_far)
      end
    end

    describe "EventsQuery site filtering" do
      let(:ward) { create(:riverside_ward) }
      let(:site) { create(:site) }
      let(:address) { create(:address, neighbourhood: ward) }
      let(:partner) { create(:partner, address:) }
      let!(:event1) do
        create(:event,
               organiser: partner,
               summary: "Event in site neighbourhood",
               dtstart: 1.hour.from_now,
               dtend: 2.hours.from_now,
               address:)
      end
      let!(:event2) do
        create(:event,
               organiser: partner,
               summary: "Second event in site",
               dtstart: 1.hour.from_now,
               dtend: 2.hours.from_now,
               address:)
      end

      before do
        site.neighbourhoods << ward
      end

      it "returns events in the site neighbourhood" do
        result = EventsQuery.new(site:).scope
        expect(result.count).to eq(2)
        expect(result).to include(event1, event2)
      end

      it "does not return events outside site neighbourhood" do
        other_ward = create(:oldtown_ward)
        other_site = create(:site)
        other_site.neighbourhoods << other_ward

        result = EventsQuery.new(site: other_site).scope
        expect(result.count).to eq(0)
      end

      it "returns events for partners with service areas in the site scope" do
        other_ward = create(:oldtown_ward)
        other_site = create(:site)
        other_site.neighbourhoods << other_ward

        # Partner adds service area in the other site's neighbourhood
        partner.service_areas.create!(neighbourhood: other_ward)

        result = EventsQuery.new(site: other_site).scope
        expect(result.count).to eq(2)
      end
    end
  end

  describe "location requirement" do
    let(:partner) { create(:partner) }

    it "requires some form of location when calendar strategy requires it" do
      # Create calendar with 'place' strategy which requires location
      place_calendar = create(:place_calendar, organiser: partner)
      event = build(:event, organiser: partner, calendar: place_calendar, address: nil, online_address: nil, place: nil)
      event.address = nil
      event.place = nil
      event.online_address = nil
      # The validation will fail if no location is set
      expect(event).not_to be_valid
      expect(event.errors[:base].first).to include("No place or address")
    end

    it "is valid with just an address" do
      event = build(:event, organiser: partner, online_address: nil, place: nil)
      expect(event).to be_valid
    end

    it "is valid with just an online address" do
      event = build(:online_event, organiser: partner, address: nil, place: nil)
      expect(event).to be_valid
    end

    it "does not require location for event strategy calendar" do
      # Default calendar factory uses 'event' strategy
      event = build(:event, organiser: partner, address: nil, online_address: nil)
      event.address = nil
      event.online_address = nil
      expect(event).to be_valid
    end
  end

  describe "html caching" do
    it "caches description HTML" do
      event = build(:event, description: "**bold text**")
      expect(event).to respond_to(:description_html)
    end

    it "caches summary HTML" do
      event = build(:event, summary: "Test Event")
      expect(event).to respond_to(:summary_html)
    end
  end

  describe "#repeat_frequency" do
    it "is nil for one-off events" do
      expect(build(:event, rrule: false).repeat_frequency).to be_nil
    end

    it "reads the OpenStruct shape written by icalendar < 2.13" do
      event = build(:event, rrule: [{ "table" => { "frequency" => "MONTHLY" } }])
      expect(event.repeat_frequency).to eq("Monthly")
    end

    it "reads the flat Struct shape written by icalendar 2.13+" do
      event = build(:event, rrule: [{ "frequency" => "WEEKLY", "by_day" => ["TH"] }])
      expect(event.repeat_frequency).to eq("Weekly")
    end

    it "is nil when the rule has no frequency" do
      expect(build(:event, rrule: [{}]).repeat_frequency).to be_nil
    end
  end
end

RSpec.describe Event, "#resolved_address", type: :model do
  it "returns the event's own address when present" do
    event = create(:event)
    expect(event.resolved_address).to eq(event.address)
  end

  it "falls back to place address when event has no address" do
    place = create(:partner)
    event = create(:event, address: nil, place:)
    expect(event.resolved_address).to eq(place.address)
  end

  it "falls back to organiser address when no address or place" do
    organiser = create(:partner)
    event = create(:event, address: nil, place: nil, organiser:)
    expect(event.resolved_address).to eq(organiser.address)
  end

  it "does not use the organiser's address when the place has none" do
    place = create(:partner, address: nil, service_areas: [create(:service_area)])
    event = build(:event, address: nil, place:, organiser: create(:partner))
    expect(event.resolved_address).to be_nil
  end

  it "returns nil when no address is available" do
    online_calendar = create(:calendar, strategy: "online_only")
    organiser = create(:partner, address: nil, service_areas: [create(:service_area)])
    event = create(:event, address: nil, place: nil, organiser:,
                           online_address: create(:online_address), calendar: online_calendar)
    expect(event.resolved_address).to be_nil
  end
end

RSpec.describe Event, "#partner_at_location", type: :model do
  it "runs the venue query once when no venue matches" do
    event = create(:event, place: nil)
    venue_queries = 0
    count_venue_queries = ->(*, payload) { venue_queries += 1 if payload[:sql].include?("can_be_assigned_events") }

    ActiveSupport::Notifications.subscribed(count_venue_queries, "sql.active_record") do
      3.times { expect(event.partner_at_location).to be_nil }
    end

    expect(venue_queries).to eq(1)
  end
end

RSpec.describe Event, "long-running", type: :model do
  let(:start) { Time.zone.local(2022, 11, 1, 10) }

  describe ".long_running?" do
    it "is false for an event of exactly 3 days" do
      expect(described_class.long_running?(start, start + 72.hours)).to be(false)
    end

    it "is true for an event a minute over 3 days" do
      expect(described_class.long_running?(start, start + 72.hours + 1.minute)).to be(true)
    end

    it "is false for an event with no end" do
      expect(described_class.long_running?(start, nil)).to be(false)
    end

    it "agrees with the long_running scope" do
      short = create(:event, dtstart: start, dtend: start + 72.hours)
      long = create(:event, dtstart: start, dtend: start + 72.hours + 1.minute)
      open_ended = create(:event, dtstart: start, dtend: nil)

      expect(described_class.long_running).to contain_exactly(long)
      expect(described_class.of_types(%w[one_off repeating])).to contain_exactly(short, open_ended)
      expect(long.long_running?).to be(true)
      expect(short.long_running?).to be(false)
    end
  end

  describe ".of_types" do
    let!(:one_off) { create(:event, dtstart: start, dtend: start + 2.hours) }
    let!(:open_ended) { create(:event, dtstart: start, dtend: nil) }
    let!(:repeating) { create(:recurring_event, dtstart: start, dtend: start + 2.hours) }
    let!(:long_one_off) { create(:event, dtstart: start, dtend: start + 10.days) }
    let!(:long_repeating) { create(:recurring_event, dtstart: start, dtend: start + 10.days) }
    # Saving turns a nil rule into false, so only a row written around the callback has none
    let!(:no_rule) { create(:event, dtstart: start, dtend: start + 2.hours).tap { it.update_column(:rrule, nil) } } # rubocop:disable Rails/SkipsModelValidations

    it "puts every event in exactly one type, long-running before repeating" do
      expect(described_class.of_types(%w[one_off])).to contain_exactly(one_off, open_ended, no_rule)
      expect(described_class.of_types(%w[repeating])).to contain_exactly(repeating)
      expect(described_class.of_types(%w[long_running])).to contain_exactly(long_one_off, long_repeating)
      expect(described_class.of_types(EventTypes::ALL)).to match_array(described_class.all)
    end

    it "finds nothing for no types" do
      expect(described_class.of_types([])).to be_empty
    end
  end

  # Specs run on 8 Nov 2022
  describe ".running_on and .upcoming_or_running" do
    let(:today) { Time.zone.today }
    let!(:on_now) { create(:event, dtstart: Time.zone.local(2022, 10, 1, 10), dtend: Time.zone.local(2022, 12, 1, 17)) }
    let!(:ended) { create(:event, dtstart: Time.zone.local(2022, 10, 1, 10), dtend: Time.zone.local(2022, 11, 7, 17)) }
    let!(:not_started) { create(:event, dtstart: Time.zone.local(2022, 11, 20, 10), dtend: Time.zone.local(2023, 1, 20, 17)) }
    let!(:started_today) { create(:event, dtstart: Time.zone.local(2022, 11, 8, 10), dtend: Time.zone.local(2022, 12, 8, 17)) }
    let!(:short_over_midnight) { create(:event, dtstart: Time.zone.local(2022, 11, 6, 10), dtend: Time.zone.local(2022, 11, 9, 9)) }

    it "picks long-running events that started before the day and have not ended" do
      expect(described_class.running_on(today)).to contain_exactly(on_now)
    end

    it "holds the future and what is running" do
      expect(described_class.upcoming_or_running(today)).to contain_exactly(on_now, not_started, started_today)
    end
  end
end
