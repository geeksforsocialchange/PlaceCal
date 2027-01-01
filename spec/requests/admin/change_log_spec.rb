# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin change log", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:root) { create(:root_user, first_name: "Robin", last_name: "Root") }
  let(:partner) { create(:partner, name: "Community Cafe") }

  def log_text = Capybara.string(response.body).find("[data-testid='change-log']").text.squish

  def follow_page(label)
    get URI.join(admin_change_log_url(host: admin_host), Capybara.string(response.body).find_link(label)[:href]).to_s
  end

  it "shows who changed a partner, and lists one save as one change" do
    ward = create(:riverside_ward)
    sign_in root
    patch admin_partner_url(partner, host: admin_host),
          params: { partner: { name: "Community Kitchen", public_name: "Jo", service_areas_attributes: { "0" => { neighbourhood_id: ward.id } } } }
    get edit_admin_partner_url(partner, host: admin_host)

    changes = Capybara.string(response.body).all("[data-testid='change-log'] > li")
    expect(changes.first.text.squish).to include(
      "Robin Root Name changed from Community Cafe to Community Kitchen", "Service areas: added #{ward.name}", "Public name changed"
    )
    expect(changes.first).to have_no_text("Jo")
  end

  it "logs nothing when the form sends back an unchanged address, and keeps the same address" do
    address = partner.address
    fields = { street_address: address.street_address, street_address2: "", street_address3: "", city: address.city, postcode: address.postcode }
    sign_in root

    expect { patch admin_partner_url(partner, host: admin_host), params: { partner: { address_attributes: fields } } }
      .not_to change(ChangeLogEntry, :count)
    expect(partner.reload.address).to eq(address)

    patch admin_partner_url(partner, host: admin_host), params: { partner: { address_attributes: fields.merge(street_address: "2 New Street") } }
    expect(partner.reload.address.street_address).to eq("2 New Street")
    expect(partner.change_log_entries.last.object_changes).to eq("address_id" => nil)
  end

  it "shows a partner admin who made changes, without email addresses" do
    PaperTrail.request(whodunnit: root.id) { partner.update!(url: "https://example.org") }
    sign_in create(:partner_admin, partner:)
    get edit_admin_partner_url(partner, host: admin_host)

    expect(log_text).to include("Robin Root URL changed")
    expect(log_text).not_to include(root.email)
  end

  it "doesn't name an account that has been deleted" do
    other = create(:citizen_user, first_name: "Gone", last_name: "Person")
    PaperTrail.request(whodunnit: other.id) { partner.update!(url: "https://example.org") }
    other.destroy!
    sign_in root
    get edit_admin_partner_url(partner, host: admin_host)

    expect(log_text).to include("A deleted account URL changed")
    expect(response.body).not_to include("Gone Person")
  end

  it "says someone made a change once their name has been removed" do
    travel_to(2.years.ago) do
      partner
      PaperTrail.request(whodunnit: root.id) { partner.update!(url: "https://example.org") }
    end
    ChangeLogEntry.prune!
    sign_in root
    get edit_admin_partner_url(partner, host: admin_host)

    expect(log_text).to include("Someone URL changed")
    expect(log_text).not_to include("Robin Root")
  end

  it "shows the log on calendars, users and sites" do
    PaperTrail.request.whodunnit = root.id
    records = [create(:calendar), create(:citizen_user), create(:site)]
    PaperTrail.request.whodunnit = nil
    sign_in root

    records.each do |record|
      get public_send(:"edit_admin_#{record.model_name.singular}_url", record, host: admin_host)
      expect(log_text).to include("Robin Root created this #{record.model_name.human.downcase}")
    end
  end

  it "shows a user's log to an admin who can't change their role" do
    admin = create(:partner_admin, partner:)
    other = create(:citizen_user, partners: [partner])
    sign_in admin
    get edit_admin_user_url(other, host: admin_host)

    expect(log_text).to include("created this user")
    expect(response.body).not_to include("user[role]")
  end

  it "pages through a record's older changes and back" do
    stub_const("ChangeLogQuery::PAGE_SIZE", 2)
    records = [partner, create(:calendar), create(:citizen_user), create(:site)]
    sign_in root

    records.each do |record|
      field = record.is_a?(User) ? :first_name : :name
      4.times { record.update!(field => "Name number #{it}") }
      get public_send(:"edit_admin_#{record.model_name.singular}_url", record, host: admin_host)
      expect(Capybara.string(response.body)).to have_css("turbo-frame#change-log a[data-turbo-frame='change-log']", text: "Older changes")
      expect(response.body).not_to include("Newer changes")
      newest = log_text

      follow_page("Older changes")
      expect(Capybara.string(response.body)).to have_link("Newer changes")
      follow_page("Newer changes")
      expect(log_text).to eq(newest)
      expect(response.body).not_to include("Newer changes")
    end
  end

  describe "the list of every change" do
    it "shows root users deleted records by name" do
      sign_in root
      delete admin_partner_url(partner, host: admin_host)
      get admin_change_log_url(host: admin_host, deleted: 1)

      expect(log_text).to include("Robin Root deleted partner Community Cafe")
      expect(log_text).not_to include("created")
    end

    it "names a deleted record on its earlier changes too" do
      partner
      PaperTrail.request(whodunnit: root.id) { partner.destroy! }
      sign_in root
      get admin_change_log_url(host: admin_host)

      expect(log_text).to include("Robin Root deleted partner Community Cafe", "PlaceCal (automatic) created partner Community Cafe")
    end

    it "writes roles the way people read them" do
      create(:citizen_user).update!(role: "national_admin")
      sign_in root
      get admin_change_log_url(host: admin_host)

      expect(log_text).to include("Role changed from Citizen to National admin")
    end

    it "pages through older changes and back" do
      stub_const("ChangeLogQuery::PAGE_SIZE", 2)
      sign_in root
      4.times { partner.update!(name: "Name number #{it}") }
      get admin_change_log_url(host: admin_host)
      expect(response.body).not_to include("Newer changes")
      newest = log_text

      follow_page("Older changes")
      expect(log_text).to include("to Name number 1").and include("to Name number 0")
      follow_page("Newer changes")
      expect(log_text).to eq(newest)
    end

    it "keeps one save together when it runs over the end of a page" do
      ward = create(:riverside_ward)
      sign_in root
      stub_const("ChangeLogQuery::PAGE_SIZE", 2)
      patch admin_partner_url(partner, host: admin_host),
            params: { partner: { name: "Community Kitchen", service_areas_attributes: { "0" => { neighbourhood_id: ward.id } } } }
      partner.reload.update!(url: "https://example.org")
      get admin_change_log_url(host: admin_host)

      expect(log_text).to include("URL changed")
      expect(log_text).not_to include("Community Cafe to Community Kitchen")
      expect(log_text).not_to include("Service areas")
    end

    it "is closed to everyone else" do
      sign_in create(:partner_admin, partner:)
      get admin_change_log_url(host: admin_host)

      expect(response).to redirect_to(admin_root_path)
    end
  end

  describe "who invited a user" do
    it "is recorded when an admin adds a user" do
      sign_in root
      post admin_users_url(host: admin_host), params: { user: { email: "new@example.org", first_name: "New", last_name: "Person", role: "citizen" } }

      expect(User.find_by(email: "new@example.org").invited_by).to eq(root)
    end

    it "is recorded when an admin is invited along with a new partner" do
      sign_in root
      partner = { name: "New Club", service_areas_attributes: { "0" => { neighbourhood_id: create(:riverside_ward).id } },
                  invited_admin: { email: "new@example.org", first_name: "New", last_name: "Person" } }
      post admin_partners_url(host: admin_host), params: { partner: }

      expect(User.find_by(email: "new@example.org")).to have_attributes(invited_by: root, partners: [Partner.find_by(name: "New Club")])
    end

    it "is cleared when the inviter's account is deleted" do
      user = create(:citizen_user, invited_by: create(:citizen_user))
      user.invited_by.destroy!

      expect(user.reload).to have_attributes(invited_by_id: nil, invited_by: nil)
    end
  end
end
