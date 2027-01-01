# frozen_string_literal: true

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
# One change to a partner, calendar, user or site: who made it, when, and what changed.
# object_changes holds [old, new] for the few fields a model lists in change_log_values, nil for other fields,
# and { "added" => ids, "removed" => ids } for linked records, so no contact details are kept here.
class ChangeLogEntry < ApplicationRecord
  include PaperTrail::VersionConcern

  # ==== Constants ====
  NAMES_KEPT_FOR = 1.year
  # Fields that say which people a record was linked to
  PEOPLE_FIELDS = %w[users site_admin_id].freeze
  PRUNE_BATCH_SIZE = 5_000

  # ==== Associations ====
  belongs_to :user, foreign_key: :whodunnit, optional: true, inverse_of: false

  # ==== Scopes ====
  scope :latest_first, -> { order(created_at: :desc, id: :desc) }
  scope :for_record, ->(record) { where(item_type: record.class.polymorphic_name, item_id: record.id) }

  # ==== Callbacks ====
  before_create { self.request_id ||= Current.request_id }

  # ==== Class methods ====

  # Logs a change that isn't an update to the record itself.
  # @param owner [ApplicationRecord] the record whose log it goes in
  # @param field [String]
  # @param change [Array, Hash, nil] as in object_changes, nil to say only that the field changed
  def self.log!(owner, field, change = nil)
    return unless PaperTrail.request.enabled?

    create!(item_type: owner.class.polymorphic_name, item_id: owner.id, event: 'update', whodunnit: PaperTrail.request.whodunnit,
            object_changes: { field => change })
  end

  # Saving a record tidies its text: empty fields become null, spaces around the text go, line endings follow the browser.
  # @return [Boolean] whether two values are the same apart from that
  def self.same_value?(old, new)
    old, new = [old, new].map { |value| value.is_a?(String) ? value.gsub("\r\n", "\n").strip : value }
    old == new || [old, new].all? { it.nil? || it.in?(['', [], '[]']) }
  end

  # After NAMES_KEPT_FOR, deletes changes to users and takes people's names off every other change.
  # Who created a partner, calendar or site stays.
  def self.prune!
    old = where(created_at: ...NAMES_KEPT_FOR.ago)
    old.where(item_type: 'User').in_batches(of: PRUNE_BATCH_SIZE).delete_all
    old.where(<<~SQL.squish).find_each(&:remove_names!)
      (whodunnit IS NOT NULL AND event <> 'create')
      OR jsonb_typeof(object_changes->'users') = 'object' OR jsonb_typeof(object_changes->'site_admin_id') = 'array'
    SQL
  end

  # ==== Instance methods ====

  def remove_names!
    kept = object_changes.to_h { |field, change| [field, field.in?(PEOPLE_FIELDS) ? nil : change] }
    kept = object_changes.except(*PEOPLE_FIELDS) if event == 'create'
    update_columns(object_changes: kept) # rubocop:disable Rails/SkipsModelValidations
    update_columns(whodunnit: nil, names_removed: true) if whodunnit && event != 'create' # rubocop:disable Rails/SkipsModelValidations
  end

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
    changes = object_changes.to_h.stringify_keys.reject { |_, change| change.is_a?(Array) && self.class.same_value?(*change) }
    self.object_changes =
      case event
      when 'create' then changes.slice(*listed).select { |_, (_, value)| value.present? }
      when 'destroy' then changes.slice('name').slice(*listed)
      else changes.to_h { |field, change| [field, field.in?(listed) || change.is_a?(Hash) ? change : nil] }
      end
  end
end
