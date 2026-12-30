# frozen_string_literal: true

# Sends one user's partner digest and records when. Re-checks that it's due, so a double enqueue can't double-send.
class PartnerDigestDeliveryJob < ApplicationJob
  # The user erased their account between enqueue and send
  discard_on ActiveJob::DeserializationError

  def perform(user)
    # Checked again here so turning the switch off also stops digests already queued
    return unless RecurringPartnerDigestJob.enabled? && due?(user)

    digest = PartnerDigest.new(user)
    return if digest.sections.empty?

    mail = PartnerDigestMailer.digest(user, digest:)
    mail.deliver_now

    # No validations: an old account that no longer validates would raise after sending, and the retry would send again
    user.update_columns(partner_digest_last_sent_at: Time.current) if mail.perform_deliveries # rubocop:disable Rails/SkipsModelValidations
  end

  private

  def due?(user)
    return false unless user.accepted_or_not_invited?

    last_sent = user.partner_digest_last_sent_at
    last_sent.nil? || last_sent <= RecurringPartnerDigestJob.send_interval.ago
  end
end
