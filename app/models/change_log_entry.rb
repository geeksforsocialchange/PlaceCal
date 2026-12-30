# frozen_string_literal: true

# == Schema Information
#
# Table name: change_log_entries
#
#  id             :bigint           not null, primary key
#  event          :string           not null
#  item_type      :string           not null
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
# One change to a partner, calendar, user or site: who made it, when, and what changed.
# object_changes holds [old, new] for the few fields a model lists in change_log_values, nil for other fields,
# and { "added" => ids, "removed" => ids } for linked records, so no contact details are kept here.
class ChangeLogEntry < ApplicationRecord
  include PaperTrail::VersionConcern

  # ==== Constants ====
  RETENTION = 1.year
  PRUNE_BATCH_SIZE = 5_000

  # ==== Associations ====
  belongs_to :user, foreign_key: :whodunnit, optional: true, inverse_of: false

  # ==== Scopes ====
  scope :latest_first, -> { order(created_at: :desc, id: :desc) }
  scope :for_record, ->(record) { where(item_type: record.class.polymorphic_name, item_id: record.id) }

  # ==== Callbacks ====
  before_create { self.request_id ||= Current.request_id }

  # ==== Class methods ====

  # Records that another record was linked to or unlinked from this one.
  # @param owner [ApplicationRecord]
  # @param field [Symbol, String] what the linked records are to the owner, e.g. :users
  # @param direction [String] "added" or "removed"
  def self.log_link!(owner, field, direction, id)
    return unless PaperTrail.request.enabled?

    create!(item_type: owner.class.polymorphic_name, item_id: owner.id, event: 'update', whodunnit: PaperTrail.request.whodunnit,
            object_changes: { field => { direction => [id] } })
  end

  # Records that a field changed, without its values.
  def self.log_field!(owner, field)
    return unless PaperTrail.request.enabled?

    create!(item_type: owner.class.polymorphic_name, item_id: owner.id, event: 'update', whodunnit: PaperTrail.request.whodunnit,
            object_changes: { field => nil })
  end

  # Deletes entries older than RETENTION, but for records that still exist keeps who created them and their latest change.
  # @return [Integer] number of deleted entries
  def self.prune!
    kept = <<~SQL.squish
      NOT EXISTS (SELECT 1 FROM change_log_entries gone WHERE gone.event = 'destroy'
        AND gone.item_type = change_log_entries.item_type AND gone.item_id = change_log_entries.item_id)
      AND (change_log_entries.event = 'create' OR NOT EXISTS (SELECT 1 FROM change_log_entries later
        WHERE later.item_type = change_log_entries.item_type AND later.item_id = change_log_entries.item_id
        AND later.id > change_log_entries.id))
    SQL
    where(created_at: ...RETENTION.ago).where.not(kept).in_batches(of: PRUNE_BATCH_SIZE).delete_all
  end

  # ==== Instance methods ====

  # PaperTrail saves every entry through here, so this is where values that shouldn't be kept are dropped.
  def save!(**options)
    keep_listed_values if new_record?
    return true if event == 'update' && object_changes.blank?

    super
  end

  private

  # ==== Private methods ====

  # Leaves a changed field's name but not its values, unless its model lists it in change_log_values
  def keep_listed_values
    listed = item_type.constantize.change_log_values
    changes = object_changes.to_h.stringify_keys.reject { |_, change| change.is_a?(Array) && change.all? { unset?(it) } }
    self.object_changes =
      case event
      when 'create' then changes.slice(*listed).select { |_, (_, value)| value.present? }
      when 'destroy' then changes.slice('name').slice(*listed)
      else changes.to_h { |field, change| [field, field.in?(listed) || change.is_a?(Hash) ? change : nil] }
      end
  end

  # An empty form field saves as "" where the column was null, which nobody would call a change
  def unset?(value)
    value.nil? || value == '' || value == [] || value == '[]'
  end
end
