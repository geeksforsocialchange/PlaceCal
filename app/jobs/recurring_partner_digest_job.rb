# frozen_string_literal: true

# Queues a digest for each partner admin who is due one, daily (config/recurring.yml).
# Pause switch: nothing is queued or sent unless PARTNER_DIGEST_ENABLED=true (ADR 0015).
class RecurringPartnerDigestJob < ApplicationJob
  STAGGER = 30.seconds

  def perform
    Appsignal::CheckIn.cron('partner_digest') do
      next unless self.class.enabled?

      # Anyone over the cap is still due tomorrow, so a backlog drains over several days
      due_users.first(self.class.daily_send_cap).each_with_index do |user, index|
        PartnerDigestDeliveryJob.set(wait: index * STAGGER).perform_later(user)
      end
    end
  end

  def self.enabled?
    ENV.fetch('PARTNER_DIGEST_ENABLED', 'false') == 'true'
  end

  # @return [ActiveSupport::Duration] per-user send interval, default quarterly
  def self.send_interval
    ENV.fetch('PARTNER_DIGEST_INTERVAL_DAYS', '90').to_i.days
  end

  # @return [Integer] max digests enqueued per daily run
  def self.daily_send_cap
    ENV.fetch('PARTNER_DIGEST_DAILY_CAP', '50').to_i
  end

  # Visible partners only: someone with nothing to show is never sent or stamped, so would hold a place in the cap forever
  # @return [Array<User>] longest-waiting first
  def self.due_users
    due = User.where(id: User.joins(:partners).merge(Partner.visible).select(:id))
              .where(invitation_token: nil) # an unanswered invitation promised no account until they accept
              .where(partner_digest_last_sent_at: [nil, ..send_interval.ago])
              .order(User.arel_table[:partner_digest_last_sent_at].asc.nulls_first, :id)

    EmailSubscription.subscribed_users(due, :partner_digest)
  end

  delegate :due_users, to: :class
  private :due_users
end
