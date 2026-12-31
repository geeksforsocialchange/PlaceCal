# frozen_string_literal: true

require "rails_helper"

RSpec.describe Partner, "status" do
  let(:contacts) { described_class::CONTACT_FIELDS.index_with { |field| field.end_with?("email") ? "sam@example.org" : nil }.merge("public_name" => "Sam") }
  let(:partner) { create(:partner, **contacts) }

  it "is active by default" do
    expect(described_class.new.status).to eq("active")
  end

  it "takes only the known statuses" do
    partner.status = "paused"
    expect(partner).not_to be_valid
  end

  it "makes only active partners that aren't hidden visible" do
    hidden = create(:partner, hidden: true, hidden_reason: "Test", hidden_blame_id: 1)
    others = %w[dormant ended].map { create(:partner, status: it) }

    expect(described_class.visible).to contain_exactly(partner)
    expect([partner, hidden, *others].map(&:visible?)).to eq([true, false, false, false])
  end

  it "doesn't unhide a hidden partner when its status changes" do
    partner.update!(hidden: true, hidden_reason: "Test", hidden_blame_id: 1, status: "ended")
    partner.update!(status: "active")

    expect(partner.reload).to be_hidden
    expect(partner).not_to be_visible
  end

  it "keeps contact details when it goes dormant" do
    partner.update!(status: "dormant")
    expect(partner.reload.public_email).to eq("sam@example.org")
  end

  describe "ending" do
    let!(:calendar) do
      create(:calendar, organiser: partner, public_contact_name: "Sam", public_contact_email: "sam@example.org", public_contact_phone: "0161 496 0000")
    end

    it "empties the contact details of the partner and its calendars" do
      partner.update!(status: "ended")

      expect(partner.reload.attributes.values_at(*described_class::CONTACT_FIELDS)).to all(be_nil)
      expect(calendar.reload).to have_attributes(public_contact_name: nil, public_contact_email: nil, public_contact_phone: nil)
    end

    it "keeps its admins, calendars and events" do
      admin = create(:partner_admin, partner:)
      event = create(:event, organiser: partner, calendar:)

      partner.update!(status: "ended")

      expect(partner.reload.users).to include(admin)
      expect(partner.calendars).to contain_exactly(calendar)
      expect(partner.events).to contain_exactly(event)
    end

    it "stops its calendars being imported until it's active again" do
      calendar.update_columns(calendar_state: "idle") # rubocop:disable Rails/SkipsModelValidations
      partner.update!(status: "ended")
      expect(calendar.queue_for_import!(true)).to be(false)
      expect(calendar.reload.calendar_state).to eq("idle")

      partner.update!(status: "active")
      expect(calendar.queue_for_import!(true)).to be(true)
    end

    it "drops an import that was already queued" do
      calendar.update_columns(calendar_state: "in_queue") # rubocop:disable Rails/SkipsModelValidations
      partner.update!(status: "ended")

      expect { CalendarImporterJob.perform_now(calendar.id, Time.current, false) }.not_to change(ImportRun, :count)
      expect(calendar.reload.calendar_state).to eq("idle")
    end

    it "doesn't save new contact details for it or its calendars" do
      partner.update!(status: "ended")
      partner.update!(public_email: "new@example.org")
      calendar.reload.update!(public_contact_email: "new@example.org")

      expect(partner.reload.public_email).to be_nil
      expect(calendar.reload.public_contact_email).to be_nil
    end

    it "clears the directory's day-long caches" do
      partner
      allow(Rails.cache).to receive(:delete_multi)

      partner.update!(status: "ended")

      expect(Rails.cache).to have_received(:delete_multi).with(DirectoryCache::KEYS)
    end

    it "logs the change of status without the contact details" do
      partner.update!(status: "ended")

      changes = partner.change_log_entries.last.object_changes
      expect(changes["status"]).to eq(%w[active ended])
      expect(changes.to_s).not_to include("sam@example.org")
    end
  end
end
