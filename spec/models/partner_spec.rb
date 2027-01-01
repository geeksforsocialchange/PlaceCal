# frozen_string_literal: true

# == Schema Information
#
# Table name: partners
#
#  id                      :bigint           not null, primary key
#  accessibility_info      :text
#  accessibility_info_html :string
#  admin_email             :string
#  admin_name              :string
#  booking_info            :text
#  calendar_email          :string
#  calendar_name           :string
#  calendar_phone          :string
#  can_be_assigned_events  :boolean          default(TRUE), not null
#  description             :text
#  description_html        :string
#  hidden                  :boolean          default(FALSE), not null
#  hidden_reason           :text
#  hidden_reason_html      :string
#  image                   :string
#  is_a_place              :boolean          default(FALSE), not null
#  name                    :string           not null
#  opening_times           :jsonb
#  partner_email           :string
#  partner_name            :string
#  partner_phone           :string
#  public_email            :string
#  public_name             :string
#  public_phone            :string
#  slug                    :string
#  social_links            :jsonb            not null
#  summary                 :string
#  summary_html            :string
#  url                     :string
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  address_id              :bigint
#  hidden_blame_id         :integer
#  parent_id               :bigint
#
# Indexes
#
#  index_partners_hidden         (hidden)
#  index_partners_lower_name_    (lower((name)::text)) UNIQUE
#  index_partners_on_address_id  (address_id)
#  index_partners_on_parent_id   (parent_id)
#  index_partners_on_slug        (slug) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (address_id => addresses.id)
#  fk_rails_...  (parent_id => partners.id)
#
require "rails_helper"

RSpec.describe Partner, type: :model do
  describe "associations" do
    it { is_expected.to have_many(:users).through(:partners_users) }
    it { is_expected.to have_many(:calendars).dependent(:destroy) }
    it { is_expected.to have_many(:events) }
    it { is_expected.to belong_to(:address).optional }
    it { is_expected.to have_many(:partner_tags).dependent(:destroy) }
    it { is_expected.to have_many(:tags).through(:partner_tags) }
    it { is_expected.to have_many(:categories).through(:partner_tags) }
    it { is_expected.to have_many(:facilities).through(:partner_tags) }
    it { is_expected.to have_many(:partnerships).through(:partner_tags) }
    it { is_expected.to have_many(:service_areas).dependent(:destroy) }
    it { is_expected.to have_many(:article_partners).dependent(:destroy) }
    it { is_expected.to have_many(:articles).through(:article_partners) }
  end

  describe "defaults" do
    it "enables event matching by default" do
      expect(described_class.new.can_be_assigned_events).to be true
    end
  end

  describe "validations" do
    # shoulda-matchers needs an existing record for uniqueness validation
    subject { create(:partner) }

    describe "name" do
      it { is_expected.to validate_presence_of(:name) }
      it { is_expected.to validate_uniqueness_of(:name).case_insensitive }

      it "requires minimum length of 5 characters" do
        partner = build(:partner, name: "1234")
        expect(partner).not_to be_valid
        expect(partner.errors[:name]).to include("must be at least 5 characters long")
      end
    end

    describe "summary and description" do
      let(:partner) { build(:partner) }

      it "allows no summary or description" do
        partner.summary = ""
        partner.description = ""
        expect(partner).to be_valid
      end

      it "allows summary without description" do
        partner.summary = "This is a test summary"
        partner.description = ""
        expect(partner).to be_valid
      end

      it "does not allow description without summary" do
        partner.summary = ""
        partner.description = "This is a description"
        expect(partner).not_to be_valid
        expect(partner.errors[:summary]).to include("cannot have a description without a summary")
      end

      it "allows both summary and description" do
        partner.summary = "This is a test summary"
        partner.description = "This is a description"
        expect(partner).to be_valid
      end

      it "limits summary to 200 characters" do
        partner.summary = "a" * 201
        expect(partner).not_to be_valid
        expect(partner.errors[:summary]).to be_present
      end
    end

    describe "url" do
      let(:partner) { build(:partner) }

      it "accepts valid URLs" do
        partner.url = "https://good-domain.com"
        partner.valid?
        expect(partner.errors[:url]).to be_empty
      end

      it "rejects invalid URLs" do
        partner.url = "htp://bad-domain.co"
        expect(partner).not_to be_valid
        expect(partner.errors[:url]).to include("is invalid")
      end

      it "allows blank URL" do
        partner.url = ""
        partner.valid?
        expect(partner.errors[:url]).to be_empty
      end
    end

    describe "phone numbers" do
      %i[public_phone partner_phone calendar_phone].each do |attribute|
        it_behaves_like "validates a UK phone number",
                        attribute:,
                        build_record: ->(number) { FactoryBot.build(:partner, attribute => number) }
      end
    end

    describe "social_links" do
      let(:partner) { build(:partner) }

      it "accepts web addresses on any site" do
        partner.social_links = ["https://bsky.app/profile/a.bsky.social", "https://social.coop/@a", "http://example.org/a"]
        partner.valid?
        expect(partner.errors[:social_links]).to be_empty
      end

      it "strips whitespace, drops blanks and duplicates, and keeps the partner's order" do
        partner.social_links = ["  https://x.com/a ", "", nil, "https://bsky.app/profile/a", "https://x.com/a"]
        expect(partner.social_links).to eq(["https://x.com/a", "https://bsky.app/profile/a"])
      end

      it "adds https:// to an address typed without a scheme" do
        partner.social_links = ["bsky.app/profile/a", "http://example.org/a"]
        expect(partner.social_links).to eq(["https://bsky.app/profile/a", "http://example.org/a"])
        expect(partner).to be_valid
      end

      it "rejects an address that isn't an http(s) link with a host" do
        partner.social_links = ["https://x.com/a", "not a link", "ftp://example.org", "https://"]
        expect(partner).not_to be_valid
        expect(partner.errors[:social_links].size).to eq(3)
        expect(partner.errors.full_messages.join).to include("not a link")
      end

      it "allows at most #{Partner::MAX_SOCIAL_LINKS} links" do
        partner.social_links = Array.new(Partner::MAX_SOCIAL_LINKS) { "https://example.org/#{it}" }
        expect(partner).to be_valid

        partner.social_links += ["https://example.org/one-too-many"]
        expect(partner).not_to be_valid
        expect(partner.errors[:social_links]).to include("can have at most #{Partner::MAX_SOCIAL_LINKS} links")
      end

      it "saves a real JSON array that defaults to empty" do
        partner = create(:partner, social_links: ["https://x.com/a"])
        expect(partner.reload.social_links).to eq(["https://x.com/a"])
        expect(described_class.where(id: partner).pick(Arel.sql("jsonb_typeof(social_links)"))).to eq("array")
        expect(described_class.new.social_links).to eq([])
      end
    end

    describe "#social_link_for" do
      it "returns the first link on that platform" do
        partner = build(:partner, social_links: ["https://bsky.app/profile/a", "https://twitter.com/old", "https://x.com/new"])
        expect(partner.social_link_for(:x)).to eq("https://twitter.com/old")
        expect(partner.social_link_for(:instagram)).to be_nil
      end
    end

    describe "address or service area requirement" do
      let(:partner) { create(:partner) }

      it "requires at least address or service area" do
        partner.service_areas.destroy_all
        partner.address = nil
        expect(partner).not_to be_valid
        expect(partner.errors[:base]).to include("Partners must have at least one of service area or address")
      end
    end
  end

  describe "service_areas nested attributes" do
    let(:ward) { create(:riverside_ward) }

    it "rejects rows with a blank neighbourhood_id" do
      # The real form submits _destroy: "false" for every kept row — the
      # reject_if must treat that as "not marked for destruction", not as
      # a present value
      partner = build(:partner, service_areas_attributes: [
                        { neighbourhood_id: ward.id, _destroy: "false" },
                        { neighbourhood_id: "", _destroy: "false" }
                      ])
      expect(partner.service_areas.size).to eq(1)
      expect(partner).to be_valid
    end

    # Regression test for issue #3356: an untouched "New Service Area" picker row
    # submits a blank neighbourhood_id, which used to build an invalid ServiceArea
    # and also fail check_neighbourhood_access for non-root admins
    it "lets a neighbourhood admin create a partner despite a leftover blank row" do
      admin = create(:neighbourhood_admin, neighbourhood: ward)
      partner = build(:partner, address: nil, accessed_by_user: admin,
                                service_areas_attributes: [
                                  { neighbourhood_id: ward.id, _destroy: "false" },
                                  { neighbourhood_id: "", _destroy: "false" }
                                ])
      expect(partner).to be_valid
    end

    it "still removes existing service areas via _destroy" do
      partner = create(:mobile_partner, service_area_wards: [ward])
      sa = partner.service_areas.reload.first
      partner.update!(service_areas_attributes: [
                        { id: sa.id, neighbourhood_id: ward.id, _destroy: "1" }
                      ])
      expect(partner.reload.service_areas).to be_empty
    end
  end

  describe "factories" do
    it "creates a valid partner" do
      partner = build(:partner)
      expect(partner).to be_valid
    end

    it "creates a riverside partner" do
      partner = create(:riverside_partner)
      expect(partner.name).to eq("Riverside Community Hub")
      expect(partner.address).to be_present
    end

    it "creates a mobile partner with service areas" do
      ward = create(:riverside_ward)
      partner = create(:mobile_partner, service_area_wards: [ward])
      expect(partner.service_areas.count).to eq(1)
    end
  end

  describe "tag associations" do
    let(:partner) { create(:partner) }

    it "can have Category tags" do
      category = create(:category_tag)
      partner.tags << category
      partner.save
      expect(partner.categories.count).to eq(1)
    end

    it "can have Facility tags" do
      facility = create(:facility_tag)
      partner.tags << facility
      partner.save
      expect(partner.facilities.count).to eq(1)
    end

    it "can have Partnership tags" do
      partnership = create(:partnership_tag)
      partner.tags << partnership
      partner.save
      expect(partner.partnerships.count).to eq(1)
    end

    it "limits Category tags to MAX_CATEGORIES" do
      (Partner::MAX_CATEGORIES + 1).times { |n| partner.categories << create(:category_tag, name: "Category #{n}") }
      partner.save
      expect(partner.errors[:categories]).to include("Partners can have a maximum of #{Partner::MAX_CATEGORIES} Category tags")
    end

    it "allows up to MAX_CATEGORIES Category tags" do
      Partner::MAX_CATEGORIES.times { |n| partner.categories << create(:category_tag, name: "Category #{n}") }
      partner.save
      expect(partner).to be_valid
    end
  end

  describe "hiding partners" do
    let(:partner) { build(:partner) }

    it "cannot be hidden without a reason" do
      partner.hidden = true
      partner.hidden_blame_id = 1
      expect(partner).not_to be_valid
    end

    it "cannot be hidden without recording who hid it" do
      partner.hidden = true
      partner.hidden_reason = "Something wrong"
      expect(partner).not_to be_valid
    end

    it "can be hidden with reason and blame_id" do
      partner.hidden = true
      partner.hidden_reason = "Something wrong"
      partner.hidden_blame_id = 1
      expect(partner).to be_valid
    end
  end

  describe "user role management" do
    let(:user) { create(:user) }
    let(:partner) { create(:partner, accessed_by_user: user) }

    it "makes user a partner_admin when assigned" do
      user.partners << partner
      user.save
      expect(user).to be_partner_admin
    end
  end

  describe "address changes" do
    let(:user) { create(:root_user) }
    let(:partner) { create(:partner, accessed_by_user: user) }

    it "can update postcode" do
      new_postcode = "ZZAD 1HC" # Hillcrest
      partner.update!(
        address_attributes: {
          id: partner.address.id,
          street_address: partner.address.street_address,
          postcode: new_postcode
        }
      )
      partner.reload
      expect(partner.address.postcode).to eq(new_postcode)
    end
  end

  describe "opening times" do
    it "handles badly formatted opening times" do
      partner = build(:partner)
      partner.opening_times = "{{ $data.openingHoursSpecifications }}"
      expect(partner.human_readable_opening_times).to be_empty
    end

    it "defaults to empty array" do
      partner = described_class.new
      expect(partner.opening_times_data).to eq("[]")
    end

    it "accepts valid JSON" do
      opening_times = [
        { opens: "09:00", closes: "17:00" },
        { opens: "09:00", closes: "17:00" }
      ].to_json

      partner = described_class.new(opening_times:)
      found = JSON.parse(partner.opening_times_data)
      expect(found.length).to eq(2)
    end

    describe "validation" do
      def spec(day, opens, closes)
        { dayOfWeek: "http://schema.org/#{day}", opens:, closes: }
      end

      it "is valid with non-overlapping times across different days" do
        partner = build(:partner, opening_times: [
          spec("Monday", "09:00", "17:00"),
          spec("Tuesday", "10:00", "20:00")
        ].to_json)

        expect(partner).to be_valid
      end

      it "is valid with non-overlapping times on the same day" do
        partner = build(:partner, opening_times: [
          spec("Monday", "09:00", "12:00"),
          spec("Monday", "13:00", "17:00")
        ].to_json)

        expect(partner).to be_valid
      end

      it "is invalid when a closing time is before its opening time" do
        partner = build(:partner, opening_times: [
          spec("Monday", "17:00", "09:00")
        ].to_json)

        expect(partner).not_to be_valid
        expect(partner.errors[:opening_times])
          .to include(I18n.t("activerecord.errors.models.partner.attributes.opening_times.end_before_start"))
      end

      it "is invalid when a closing time equals its opening time" do
        partner = build(:partner, opening_times: [
          spec("Monday", "09:00", "09:00")
        ].to_json)

        expect(partner).not_to be_valid
        expect(partner.errors[:opening_times])
          .to include(I18n.t("activerecord.errors.models.partner.attributes.opening_times.end_before_start"))
      end

      it "is invalid when two ranges overlap on the same day" do
        partner = build(:partner, opening_times: [
          spec("Monday", "09:00", "13:00"),
          spec("Monday", "12:00", "17:00")
        ].to_json)

        expect(partner).not_to be_valid
        expect(partner.errors[:opening_times])
          .to include(I18n.t("activerecord.errors.models.partner.attributes.opening_times.overlapping"))
      end

      it "accepts http and https schema.org day URLs" do
        partner = build(:partner, opening_times: [
          { dayOfWeek: "http://schema.org/Monday", opens: "09:00", closes: "17:00" },
          { dayOfWeek: "https://schema.org/Tuesday", opens: "09:00", closes: "17:00" }
        ].to_json)

        expect(partner).to be_valid
      end

      it "is invalid when a day is not a schema.org day URL" do
        ["Monday", "http://schema.org/Funday", '<b id="probe">Mon', nil].each do |day|
          partner = build(:partner, opening_times: [{ dayOfWeek: day, opens: "09:00", closes: "17:00" }].to_json)

          expect(partner).not_to be_valid
          expect(partner.errors[:opening_times])
            .to include(I18n.t("activerecord.errors.models.partner.attributes.opening_times.invalid_day"))
        end
      end

      it "keeps a stored legacy day valid when the opening times are reformatted or reordered" do
        partner = create(:partner)
        stored = [{ dayOfWeek: "Monday", opens: "09:00", closes: "17:00" },
                  { dayOfWeek: "http://schema.org/Tuesday", opens: "09:00", closes: "17:00" }].to_json
        partner.update_columns(opening_times: stored) # rubocop:disable Rails/SkipsModelValidations -- simulates a legacy stored value

        resaved = JSON.pretty_generate(JSON.parse(stored).reverse)
        expect(partner.reload.update(opening_times: resaved)).to be(true)
      end

      it "rejects a new bad day alongside a stored legacy day" do
        partner = create(:partner)
        stored = [{ dayOfWeek: "Monday", opens: "09:00", closes: "17:00" }].to_json
        partner.update_columns(opening_times: stored) # rubocop:disable Rails/SkipsModelValidations -- simulates a legacy stored value

        updated = [{ dayOfWeek: "Monday", opens: "09:00", closes: "17:00" },
                   { dayOfWeek: "Funday", opens: "09:00", closes: "17:00" }].to_json
        expect(partner.reload.update(opening_times: updated)).to be(false)
        expect(partner.errors[:opening_times])
          .to include(I18n.t("activerecord.errors.models.partner.attributes.opening_times.invalid_day"))
      end

      it "allows identical times on different days without flagging overlap" do
        partner = build(:partner, opening_times: [
          spec("Monday", "09:00", "17:00"),
          spec("Tuesday", "09:00", "17:00")
        ].to_json)

        expect(partner).to be_valid
      end
    end
  end

  describe "scopes" do
    describe ".visible" do
      it "excludes hidden partners" do
        visible = create(:partner)
        hidden = create(:partner, hidden: true, hidden_reason: "Test", hidden_blame_id: 1)

        expect(described_class.visible).to include(visible)
        expect(described_class.visible).not_to include(hidden)
      end
    end
  end

  describe ".matching_venue_for" do
    it "matches a venue by name and postcode, but not once it is hidden" do
      venue = create(:partner, name: "Community Hall", can_be_assigned_events: true)
      event_address = build(:address, street_address: "Community Hall", postcode: venue.address.postcode)

      expect(described_class.matching_venue_for(event_address)).to eq(venue)

      venue.update!(hidden: true, hidden_reason: "Test", hidden_blame_id: 1)
      expect(described_class.matching_venue_for(event_address)).to be_nil
    end
  end

  describe "#can_clear_address?" do
    let(:ward) { create(:riverside_ward) }

    it "returns false when partner has no address" do
      partner = build(:partner, address: nil)
      partner.service_areas.build(neighbourhood: ward)
      expect(partner.can_clear_address?).to be false
    end

    it "returns false when partner has no service areas" do
      partner = build(:partner)
      expect(partner.can_clear_address?).to be false
    end

    it "returns true for root user with address and service areas" do
      root = create(:root_user)
      partner = build(:partner)
      partner.service_areas.build(neighbourhood: ward)
      expect(partner.can_clear_address?(root)).to be true
    end

    it "returns true for partner admin" do
      citizen = create(:user)
      partner = create(:partner)
      partner.service_areas.create(neighbourhood: ward)
      citizen.partners << partner
      expect(partner.can_clear_address?(citizen)).to be true
    end
  end

  describe "#neighbourhood_name_for_site" do
    let(:partner) { create(:riverside_partner) }

    it "returns ward name at ward level" do
      expect(partner.neighbourhood_name_for_site("ward")).to eq("Riverside")
    end
  end

  describe "#contactable?" do
    it "is true when any public contact method is present" do
      expect(build(:partner, public_email: "hi@example.org").contactable?).to be true
    end

    it "is false when every public contact method is blank" do
      partner = build(:partner,
                      public_email: nil, public_phone: nil, url: nil, social_links: [])
      expect(partner.contactable?).to be false
    end

    it "is true when the partner only has a social link" do
      partner = build(:partner, public_email: nil, public_phone: nil, url: nil, social_links: ["https://x.com/a"])
      expect(partner.contactable?).to be true
    end
  end

  describe "#destroy" do
    let(:venue) { create(:partner) }
    let(:other_organiser) { create(:partner) }

    it "is blocked while another organiser's calendar needs it as its default place" do
      create(:calendar, name: "Weekly sessions", organiser: other_organiser, place: venue, strategy: "place")

      expect(venue.destroy).to be(false)
      expect(venue.errors.full_messages.to_sentence).to include("Weekly sessions (#{other_organiser.name})")
      expect(described_class.exists?(venue.id)).to be(true)
    end

    it "clears the place on other organisers' calendars and events that don't need it" do
      calendar = create(:calendar, organiser: other_organiser, place: venue, strategy: "event")
      event = create(:event, organiser: other_organiser, calendar:, place: venue)

      expect(venue.destroy).to be_truthy
      expect(calendar.reload.place).to be_nil
      expect(event.reload.place).to be_nil
    end

    it "keeps an address that another organiser's event still uses" do
      calendar = create(:calendar, organiser: other_organiser, strategy: "event")
      event = create(:event, organiser: other_organiser, calendar:, place: venue, address: venue.address)

      expect(venue.destroy).to be_truthy
      expect(event.reload.address).to be_present
    end

    it "deletes a partner whose own calendar uses it as its default place" do
      calendar = create(:calendar, organiser: venue, place: venue, strategy: "place")
      create(:event, organiser: venue, calendar:, place: venue, address: venue.address)
      address_id = venue.address_id

      expect(venue.destroy).to be_truthy
      expect(Calendar.exists?(calendar.id)).to be(false)
      expect(Address.exists?(address_id)).to be(false)
    end
  end
end
