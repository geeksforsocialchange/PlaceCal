# frozen_string_literal: true

require "rails_helper"

RSpec.describe PartnerDigestMailer, type: :mailer do
  let(:partner) { create(:partner, name: "Riverside Community Hub") }
  let(:user) { create(:partner_admin, partner:, partner_digest_last_sent_at: 90.days.ago) }

  def body_of(email)
    email.parts.map(&:decoded).join
  end

  describe "#digest" do
    let(:email) { described_class.digest(user) }

    it "is multipart with HTML and plain-text parts" do
      expect(email.parts.map(&:mime_type)).to contain_exactly("text/html", "text/plain")
    end

    it "includes the confirm, preferences, sign-in and password reset links in both parts" do
      email.parts.each do |part|
        expect(part.decoded).to include("confirm-partner-info")
        expect(part.decoded).to include("email-preferences")
        expect(part.decoded).to include("/users/sign_in")
        expect(part.decoded).to include("/users/password/new")
      end
    end

    it "greets the person by name, with no missing copy" do
      user.update!(first_name: "Jo", last_name: "Bloggs")

      email.parts.each do |part|
        expect(part.decoded).to include("Hello Jo Bloggs,")
        expect(part.decoded).not_to match(/translation missing/i)
      end
    end

    it "carries the one-click unsubscribe headers from the guard" do
      email.deliver_now
      expect(email.header["List-Unsubscribe-Post"].value).to eq "List-Unsubscribe=One-Click"
    end

    it "is suppressed for a user unsubscribed from partner_digest" do
      EmailSubscription.set(user, :partner_digest, false, source: :unsubscribe_link)

      expect { described_class.digest(user).deliver_now }
        .not_to change(ActionMailer::Base.deliveries, :count)
    end

    context "calendar state variants" do
      it "renders the healthy variant with upcoming events" do
        create(:calendar, organiser: partner, last_import_at: 1.day.ago)
        create(:event, organiser: partner, dtstart: 3.days.from_now, summary: "Drop-in gardening morning")

        body = body_of(email)
        expect(body).to include(I18n.t("mailers.partner_digest.healthy.status"))
        expect(body).to include("Drop-in gardening morning")
      end

      it "gives event times with am or pm and leaves out cancelled events" do
        create(:event, organiser: partner, dtstart: 1.week.from_now.change(hour: 14), summary: "Afternoon tea")
        create(:event, organiser: partner, dtstart: 3.days.from_now, summary: "Called off", status: "cancelled")

        body = body_of(email)
        expect(body).to include("2:00pm: ")
        expect(body).not_to include("Called off")
      end

      it "renders the failing variant with a plain-language reason" do
        create(:calendar, organiser: partner).update!(calendar_state: "bad_source")

        expect(body_of(email)).to include(I18n.t("mailers.partner_digest.failing.reasons.bad_source"))
      end

      it "renders the no-calendar variant without implying breakage" do
        expect(body_of(email)).to include(I18n.t("mailers.partner_digest.no_calendar.status"))
      end
    end

    context "when they never accepted their invitation" do
      before { User.find(user.id).tap { it.update!(invitation_token: "abc", encrypted_password: "") } }

      it "offers a way to set a password instead of signing in" do
        described_class.digest(user.reload).parts.each do |part|
          expect(part.decoded).to include("Get a link to set your password")
          expect(part.decoded).to include("/users/password/new")
          expect(part.decoded).not_to include("/users/sign_in")
        end
      end

      it "links somewhere that works: setting a password activates the account" do
        token = user.reload.send_reset_password_instructions
        User.reset_password_by_token(reset_password_token: token, password: "new password", password_confirmation: "new password")

        expect(user.reload).to have_attributes(invited_to_sign_up?: false, active_for_authentication?: true)
      end
    end

    context "intro variants" do
      it "uses the extended first-contact intro when no digest has ever been sent" do
        user.update!(partner_digest_last_sent_at: nil)

        body = body_of(described_class.digest(user))
        expect(body).to include(I18n.t("mailers.partner_digest.first_contact.what_is_placecal"))
        expect(body).not_to include(I18n.t("mailers.partner_digest.intro"))
      end

      it "acknowledges an account set up over a year ago, with the date" do
        user.update!(partner_digest_last_sent_at: nil, created_at: Time.zone.local(2021, 3, 9, 12))

        described_class.digest(user).parts.each { expect(it.decoded).to include("Your account was set up on 9 March 2021.") }
      end

      it "doesn't call a newer account old" do
        user.update!(partner_digest_last_sent_at: nil, created_at: 11.months.ago)

        expect(body_of(described_class.digest(user))).not_to include("a long time ago")
      end

      it "names the person who invited them" do
        inviter = create(:root, first_name: "Sam", last_name: "Organiser")
        user.update!(partner_digest_last_sent_at: nil, invited_by: inviter, created_at: Time.zone.local(2021, 3, 9, 12))

        described_class.digest(user).parts.each do |part|
          expect(part.decoded).to include("Sam Organiser set up your account on 9 March 2021.")
          expect(part.decoded).not_to include("have a record of who added you")
        end
      end

      it "says there's no record when the inviter's account has gone" do
        inviter = create(:root)
        user.update!(partner_digest_last_sent_at: nil, invited_by: inviter)
        inviter.delete

        described_class.digest(user.class.find(user.id)).parts.each { expect(it.decoded).to include("have a record of who added you") }
      end

      it "uses the standard intro for subsequent digests" do
        body = body_of(email)
        expect(body).to include(I18n.t("mailers.partner_digest.intro"))
        expect(body).not_to include(I18n.t("mailers.partner_digest.first_contact.what_is_placecal"))
      end
    end
  end
end
