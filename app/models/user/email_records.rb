# frozen_string_literal: true

# Email consent, listing confirmations and broadcasts tied to a user (ADR 0015)
module User::EmailRecords
  extend ActiveSupport::Concern

  included do
    attribute :partner_digest_last_sent_at, :datetime # nil = never sent (first-contact variant)

    # Own email consent records are erased with the account (right to
    # erasure; delete_all bypasses the events' append-only guard), while
    # records of this user acting on others (consent recording, broadcasts)
    # outlive it via nullify.
    has_many :email_subscriptions, dependent: :delete_all
    has_many :email_subscription_events, dependent: :delete_all
    has_many :authored_email_subscription_events, class_name: 'EmailSubscriptionEvent',
                                                  foreign_key: :actor_id, inverse_of: :actor,
                                                  dependent: :nullify
    has_many :recorded_partner_consents, class_name: 'PartnerConsent',
                                         foreign_key: :recorded_by_id, inverse_of: :recorded_by,
                                         dependent: :nullify
    has_many :sent_partnership_broadcasts, class_name: 'PartnershipBroadcast',
                                           foreign_key: :sender_id, inverse_of: :sender,
                                           dependent: :nullify
    has_many :info_confirmed_partners, class_name: 'Partner',
                                       foreign_key: :info_confirmed_by_id, inverse_of: :info_confirmed_by,
                                       dependent: :nullify
  end

  # Nil when no inviter was recorded, or their account has gone
  def inviter_name = invited_by&.full_name.presence
end
