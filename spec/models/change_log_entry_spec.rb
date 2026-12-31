# frozen_string_literal: true

require "rails_helper"

# == Schema Information
#
# Table name: change_log_entries
#
#  id             :bigint           not null, primary key
#  event          :string           not null
#  item_type      :string           not null
#  names_removed  :boolean          default(FALSE), not null
#  object_changes :jsonb            not null
#  whodunnit      :bigint
#  created_at     :datetime         not null
#  item_id        :bigint           not null
#  request_id     :string
#
# Indexes
#
#  index_change_log_entries_on_created_at  (created_at)
#  index_change_log_entries_on_item        (item_type,item_id,created_at)
#
RSpec.describe ChangeLogEntry do
  let(:actor) { create(:root_user) }

  before { PaperTrail.request.whodunnit = actor.id }

  def log_of(record) = described_class.for_record(record).order(:id)
  def changes_to(record) = log_of(record).map(&:object_changes)

  it "logs who created, changed and deleted a partner" do
    partner = create(:partner, name: "Community Cafe")
    partner.update!(name: "Community Kitchen")
    partner.destroy!

    own = log_of(partner).select { |entry| entry.object_changes.key?("name") }
    expect(own.map(&:event)).to eq(%w[create update destroy])
    expect(own.map(&:user)).to all(eq(actor))
    expect(own[1].object_changes).to eq("name" => ["Community Cafe", "Community Kitchen"])
    expect(own[2].object_changes).to eq("name" => ["Community Kitchen", nil])
  end

  it "logs that contact details and free text changed, but never what they say" do
    partner = create(:partner)
    described_class.delete_all
    partner.update!(public_email: "jo@example.org", public_name: "Jo", partner_phone: "0161 496 0000", summary: "Call Jo", description: "Ask for Jo")

    entry = described_class.sole
    expect(entry.object_changes).to eq(
      "public_email" => nil, "public_name" => nil, "partner_phone" => nil, "summary" => nil, "description" => nil
    )
  end

  it "keeps no personal details of users, from creation to deletion" do
    user = create(:citizen_user, first_name: "Josephine", last_name: "Bloggsworth", email: "josephine@example.org", phone: "0161 496 0000")
    user.update!(first_name: "Joanna")
    user.destroy!

    expect(log_of(user).map(&:event)).to eq(%w[create update destroy])
    expect(described_class.pluck(:object_changes).to_json).not_to match(/Jos|Joanna|Bloggs|496/i)
  end

  it "never keeps a calendar's address or API token, which can be secrets" do
    calendar = create(:calendar)
    described_class.delete_all
    calendar.update!(source: "https://example.com/private-abc123.ics", api_token: "s3cret", name: "New name")

    expect(described_class.sole.object_changes).to match("source" => nil, "api_token" => nil, "name" => [a_kind_of(String), "New name"])
    expect(described_class.sole.object_changes.to_json).not_to match(/abc123|s3cret/)
  end

  it "ignores empty form fields saved over nulls" do
    partner = create(:partner, public_name: nil, booking_info: nil)
    described_class.delete_all
    partner.update!(public_name: "", booking_info: "")

    expect(described_class.count).to eq(0)
  end

  it "ignores saving a partner that tidies the spaces, empty fields and line endings in older text" do
    partner = create(:partner, summary: "A summary", description: "One\n\nTwo")
    partner.update_columns(name: "#{partner.name} ", summary: " A summary\n") # rubocop:disable Rails/SkipsModelValidations
    partner.address.update_columns(street_address: "#{partner.address.street_address} ", street_address2: "", city: " Manchester") # rubocop:disable Rails/SkipsModelValidations
    described_class.delete_all
    Partner.find(partner.id).update!(description: "One\r\n\r\nTwo")

    expect(partner.address.reload.street_address2).to be_nil
    expect(described_class.count).to eq(0)
  end

  it "logs a change to where a description's paragraphs break" do
    partner = create(:partner, description: "One\n\nTwo")
    described_class.delete_all
    partner.update!(description: "One Two")

    expect(described_class.sole.object_changes).to eq("description" => nil)
  end

  it "logs hiding a partner" do
    partner = create(:partner)
    described_class.delete_all
    partner.update!(hidden: true, hidden_reason: "Closed", hidden_blame_id: actor.id)

    expect(described_class.sole.object_changes).to eq("hidden" => [false, true], "hidden_reason" => nil)
  end

  it "logs nothing when an import runs" do
    calendar = create(:calendar)
    described_class.delete_all

    calendar.queue_for_import!(true)
    calendar.flag_start_import_job!
    calendar.flag_checksum_change!("abc")
    calendar.flag_complete_import_job!([], "ical")
    calendar.flag_error_import_job!("Broken")

    expect(described_class.count).to eq(0)
  end

  it "logs a user signing in as nothing" do
    user = create(:citizen_user)
    described_class.delete_all
    user.update!(sign_in_count: 3, current_sign_in_at: Time.current, reset_password_token: "abc")

    expect(described_class.count).to eq(0)
  end

  it "keeps more than PaperTrail's global limit of five changes" do
    partner = create(:partner)
    described_class.delete_all
    8.times { partner.update!(name: "Partner number #{it}") }

    expect(described_class.count).to eq(8)
  end

  it "logs a change to a partner's address" do
    partner = create(:partner)
    described_class.delete_all
    partner.address.update!(street_address: "1 New Street")

    expect(changes_to(partner)).to eq([{ "address_id" => nil }])
  end

  it "keeps who made a change out of the event history" do
    event = create(:event)
    event.update!(summary: "New name")

    expect(event.versions.pluck(:whodunnit)).to all(be_nil)
    expect(event.versions.last.event).to eq("update")
  end

  describe "linked records" do
    let(:partner) { create(:partner) }
    let(:user) { create(:citizen_user) }

    before do
      partner
      user
      described_class.delete_all
    end

    it "logs a new admin on both the partner and the user, whichever side it was done from" do
      partner.update!(user_ids: [user.id])
      expect(changes_to(partner)).to eq([{ "users" => { "added" => [user.id] } }])
      expect(changes_to(user)).to eq([{ "partners" => { "added" => [partner.id] } }])

      user.reload.update!(partner_ids: [])
      expect(changes_to(partner).last).to eq("users" => { "removed" => [user.id] })
      expect(changes_to(user).last).to eq("partners" => { "removed" => [partner.id] })
    end

    it "logs partnerships changed from the partner or from the partnership" do
      partnership = create(:partnership)
      partnership.update!(partner_ids: [partner.id])
      partner.reload.update!(partnership_ids: [])

      expect(changes_to(partner)).to eq([{ "partnerships" => { "added" => [partnership.id] } }, { "partnerships" => { "removed" => [partnership.id] } }])
    end

    it "logs service areas added and removed on the partner form" do
      ward = create(:riverside_ward)
      partner.update!(service_areas_attributes: [{ neighbourhood_id: ward.id }])
      partner.update!(service_areas_attributes: [{ id: partner.service_areas.sole.id, _destroy: "1" }])

      expect(changes_to(partner)).to eq([{ "service_areas" => { "added" => [ward.id] } }, { "service_areas" => { "removed" => [ward.id] } }])
    end

    it "logs neighbourhood admins changed from the neighbourhood" do
      ward = create(:riverside_ward)
      ward.update!(user_ids: [user.id])
      ward.reload.update!(user_ids: [])

      expect(changes_to(user)).to eq([{ "neighbourhoods" => { "added" => [ward.id] } }, { "neighbourhoods" => { "removed" => [ward.id] } }])
      expect(User).to exist(user.id)
    end

    it "logs an existing service area being changed to another one" do
      old_ward = create(:riverside_ward)
      new_ward = create(:oldtown_ward)
      service_area = create(:service_area, partner:, neighbourhood: old_ward)
      described_class.delete_all
      service_area.update!(neighbourhood: new_ward)

      expect(changes_to(partner)).to eq([{ "service_areas" => { "removed" => [old_ward.id], "added" => [new_ward.id] } }])
    end

    it "logs a deleted venue or site admin on the calendar and site that used them" do
      calendar = create(:calendar, place: partner, strategy: "event")
      site = create(:site, site_admin: user)
      described_class.delete_all
      Partner.find(partner.id).destroy!
      User.find(user.id).destroy!

      expect(changes_to(calendar)).to eq([{ "place_id" => [partner.id, nil] }])
      expect(changes_to(site)).to eq([{ "site_admin_id" => [user.id, nil] }])
    end

    it "logs an admin's account being deleted on their partner, and keeps the partner" do
      partner.update!(user_ids: [user.id])
      described_class.delete_all
      User.find(user.id).destroy!

      expect(Partner).to exist(partner.id)
      expect(changes_to(partner)).to eq([{ "users" => { "removed" => [user.id] } }])
      expect(log_of(user).map(&:event)).to eq(%w[destroy])
    end

    it "keeps the users, tags and neighbourhoods of a deleted partner" do
      partnership = create(:partnership)
      partner.update!(user_ids: [user.id], partnership_ids: [partnership.id])
      Partner.find(partner.id).destroy!

      expect(User).to exist(user.id)
      expect(Partnership).to exist(partnership.id)
      expect(changes_to(user).last).to eq("partners" => { "removed" => [partner.id] })
    end
  end

  describe ".prune!" do
    before do
      actor
      described_class.delete_all
    end

    def entry(event, age, item_type: "Partner", changes: { "name" => %w[a b] })
      described_class.create!(item_type:, item_id: 1, event:, whodunnit: actor.id, created_at: age.ago, object_changes: changes)
    end

    it "keeps old changes to partners, without the name of who made them" do
      old = entry("update", 2.years)
      deleted = entry("destroy", 2.years)
      recent = entry("update", 11.months)
      described_class.prune!

      expect(old.reload).to have_attributes(whodunnit: nil, names_removed: true, object_changes: { "name" => %w[a b] })
      expect(deleted.reload).to have_attributes(whodunnit: nil, names_removed: true)
      expect(recent.reload).to have_attributes(whodunnit: actor.id, names_removed: false)
    end

    it "keeps who created a partner" do
      created = entry("create", 3.years)
      described_class.prune!

      expect(created.reload.user).to eq(actor)
    end

    it "removes which people were made admins, but not that admins changed" do
      admins = entry("update", 2.years, changes: { "users" => { "added" => [actor.id] }, "name" => %w[a b] })
      created = entry("create", 2.years, item_type: "Site", changes: { "site_admin_id" => [nil, actor.id], "name" => [nil, "b"] })
      described_class.prune!

      expect(admins.reload.object_changes).to eq("users" => nil, "name" => %w[a b])
      expect(created.reload.object_changes).to eq("name" => [nil, "b"])
    end

    it "leaves automatic changes as they are, and changes nothing the second time" do
      automatic = entry("update", 2.years)
      automatic.update_columns(whodunnit: nil) # rubocop:disable Rails/SkipsModelValidations
      entry("update", 2.years, changes: { "users" => { "removed" => [actor.id] } })
      described_class.prune!

      expect(automatic.reload.names_removed).to be(false)
      expect { described_class.prune! }.not_to(change { described_class.order(:id).map(&:attributes) })
    end

    it "deletes changes to users" do
      entry("create", 3.years, item_type: "User", changes: { "role" => [nil, "root"] })
      entry("update", 13.months, item_type: "User", changes: { "role" => %w[citizen root] })
      recent = entry("update", 11.months, item_type: "User", changes: { "role" => %w[root citizen] })
      described_class.prune!

      expect(described_class.all).to contain_exactly(recent)
    end
  end
end
