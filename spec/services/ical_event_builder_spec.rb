# frozen_string_literal: true

require "rails_helper"

RSpec.describe IcalEventBuilder do
  describe ".call" do
    let(:event) do
      build_stubbed(:event, id: 42, summary: "Community meal", description: "Bring food\\nShare stories\\, together",
                            status: "postponed", address: build_stubbed(:address, street_address: "Town Hall"))
    end

    it "builds an iCalendar event with a unique PlaceCal URL and unescaped text" do
      ical_event = described_class.call(event, "https://example.org")

      expect(ical_event.uid.to_s).to eq("event-42@placecal.org")
      expect(ical_event.dtstart.to_time).to eq(event.dtstart)
      expect(ical_event.dtend.to_time).to eq(event.dtend)
      expect(ical_event.summary.to_s).to eq("Community meal")
      expect(ical_event.description.to_s).to eq("Bring food\nShare stories, together\n\nhttps://example.org/events/42-community-meal")
      expect(ical_event.url.to_s).to eq("https://example.org/events/42-community-meal")
      expect(ical_event.location.to_s).to eq(event.location)
      expect(ical_event.status.to_s).to eq("TENTATIVE")
    end

    it "maps cancelled events to the iCalendar cancelled status" do
      ical_event = described_class.call(event, "https://example.org")
      event.status = "cancelled"

      expect(described_class.call(event, "https://example.org").status.to_s).to eq("CANCELLED")
      expect(ical_event.status.to_s).to eq("TENTATIVE")
    end

    it "leaves scheduled events without an iCalendar status" do
      event.status = "scheduled"

      expect(described_class.call(event, "https://example.org").status).to be_nil
    end

    it "handles a nil description" do
      event.description = nil

      expect(described_class.call(event, "https://example.org").description.to_s)
        .to eq("\n\nhttps://example.org/events/42-community-meal")
    end
  end
end
