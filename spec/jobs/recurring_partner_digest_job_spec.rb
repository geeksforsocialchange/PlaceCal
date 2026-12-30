# frozen_string_literal: true

require "rails_helper"

RSpec.describe RecurringPartnerDigestJob do
  include ActiveJob::TestHelper

  context "when disabled (the default — launch gate)" do
    it "enqueues nothing even with due users" do
      create(:partner_admin)

      expect { described_class.perform_now }
        .not_to have_enqueued_job(PartnerDigestDeliveryJob)
    end
  end

  context "when enabled" do
    before { allow(described_class).to receive(:enabled?).and_return(true) }

    it "enqueues one staggered delivery job per due user" do
      never_sent = create(:partner_admin)
      overdue = create(:partner_admin, partner_digest_last_sent_at: 91.days.ago)

      described_class.perform_now

      jobs = enqueued_jobs.select { |j| j["job_class"] == "PartnerDigestDeliveryJob" }
      expect(jobs.size).to eq 2
      expect(jobs.flat_map { |j| j["arguments"] }.map { |a| a["_aj_globalid"] })
        .to contain_exactly(never_sent.to_global_id.to_s, overdue.to_global_id.to_s)
    end

    it "skips users sent more recently than the interval" do
      create(:partner_admin, partner_digest_last_sent_at: 1.month.ago)

      expect { described_class.perform_now }
        .not_to have_enqueued_job(PartnerDigestDeliveryJob)
    end

    it "skips people who never accepted their invitation" do
      create(:partner_admin, invitation_token: "abc", invitation_accepted_at: nil)

      expect { described_class.perform_now }.not_to have_enqueued_job(PartnerDigestDeliveryJob)
    end

    it "skips users with no partners" do
      create(:user)

      expect { described_class.perform_now }
        .not_to have_enqueued_job(PartnerDigestDeliveryJob)
    end

    it "skips unsubscribed users" do
      user = create(:partner_admin)
      EmailSubscription.set(user, :partner_digest, false, source: :unsubscribe_link)

      expect { described_class.perform_now }
        .not_to have_enqueued_job(PartnerDigestDeliveryJob)
    end

    it "keeps people with only hidden partners out of the cap" do
      allow(described_class).to receive(:daily_send_cap).and_return(1)
      create(:partner_admin).partners.first.update_columns(hidden: true) # rubocop:disable Rails/SkipsModelValidations
      visible = create(:partner_admin)

      described_class.perform_now

      expect(PartnerDigestDeliveryJob).to have_been_enqueued.once.with(visible)
    end

    it "caps each run so a backlog drains over several days" do
      allow(described_class).to receive(:daily_send_cap).and_return(1)
      create_list(:partner_admin, 2)

      described_class.perform_now

      jobs = enqueued_jobs.select { |j| j["job_class"] == "PartnerDigestDeliveryJob" }
      expect(jobs.size).to eq 1
    end
  end
end
