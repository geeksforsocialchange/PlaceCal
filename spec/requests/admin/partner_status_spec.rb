# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Changing a partner's status", type: :request do
  let(:user) { create(:partner_admin) }
  let(:partner) { user.partners.first }

  before { sign_in user }

  def save_status(status, **attributes)
    patch admin_partner_url(partner, host: admin_host), params: { partner: { status:, **attributes } }
  end

  it "offers the statuses, with the warning about ending" do
    get edit_admin_partner_url(partner, host: admin_host)

    expect(response.parsed_body.css('input[name="partner[status]"][type="radio"]').pluck("value")).to eq(%w[active dormant ended])
    expect(response.body).to include(I18n.t("admin.partners.status.end_warning.title"))
  end

  it "lets a partner admin make their partner dormant, then active again, without emails" do
    expect { save_status("dormant") }.not_to(change { ActionMailer::Base.deliveries.count })
    expect(partner.reload.status).to eq("dormant")

    get edit_admin_partner_url(partner, host: admin_host)
    expect(response.body).to include(CGI.escapeHTML(I18n.t("admin.partners.status.banner.dormant")))

    save_status("active")
    expect(partner.reload.status).to eq("active")
  end

  it "doesn't end a partner until the warning is ticked" do
    partner.update!(public_email: "sam@example.org")

    save_status("ended", end_confirmed: "0")

    expect(response).to have_http_status(:unprocessable_content)
    expect(partner.reload).to have_attributes(status: "active", public_email: "sam@example.org")
  end

  it "ends a partner, whose admin can still open it and make it active again" do
    save_status("ended", end_confirmed: "1")
    expect(partner.reload.status).to eq("ended")

    get edit_admin_partner_url(partner, host: admin_host)
    expect(response).to be_successful

    save_status("active", end_confirmed: "0")
    expect(partner.reload.status).to eq("active")
  end

  it "doesn't import an ended partner's calendar" do
    calendar = create(:calendar, organiser: partner)
    calendar.update_columns(calendar_state: "idle") # rubocop:disable Rails/SkipsModelValidations
    partner.update!(status: "ended")

    post import_admin_calendar_url(calendar, host: admin_host)

    expect(flash[:danger]).to eq(I18n.t("admin.calendars.flash.partner_ended"))
    expect(calendar.reload.calendar_state).to eq("idle")
  end

  it "marks dormant partners in the partner list" do
    partner.update!(status: "dormant")

    get admin_partners_url(host: admin_host, format: :json)

    expect(response.body).to include("Dormant")
  end
end
