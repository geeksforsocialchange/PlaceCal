# frozen_string_literal: true

# Reads the change log for display: one Change per save, with the names of everyone and everything it mentions.
class ChangeLogQuery
  PAGE_SIZE = 100

  # The model that each field's ids belong to
  LINKED = {
    'users' => User, 'site_admin_id' => User,
    'partners' => Partner, 'organiser_id' => Partner, 'place_id' => Partner, 'parent_id' => Partner,
    'partnerships' => Tag, 'categories' => Tag, 'facilities' => Tag,
    'neighbourhoods' => Neighbourhood, 'service_areas' => Neighbourhood
  }.freeze

  # Everything one save did to one record
  Change = Data.define(:entries) do
    delegate :item_type, :item_id, :whodunnit, :user, :created_at, to: :main

    # The entry that says what happened: links logged in the same save come second to the record being created or deleted
    def main = entries.find { it.event == event }

    def name_removed? = main.names_removed && main.whodunnit.nil?

    def event
      %w[destroy create].find { |event| entries.any? { it.event == event } } || 'update'
    end

    # @return [Array<Array(String, Object)>] field and change pairs, in the order they were made
    def fields
      entries.sort_by(&:id).flat_map { it.object_changes.to_a }.group_by(&:first).map { |field, pairs| [field, merge(pairs.map(&:last))] }
    end

    private

    def merge(changes)
      return changes.last unless changes.all?(Hash)

      changes.reduce { |all, change| all.merge(change) { |_, ids, more| ids + more } }
    end
  end

  # @param scope [ActiveRecord::Relation<ChangeLogEntry>]
  # @param before [Integer, nil] only entries with a lower id, for the next page
  def initialize(scope = ChangeLogEntry.all, before: nil)
    @scope = before ? scope.where(id: ...before) : scope
  end

  # @return [Array<Change>] newest first
  def changes
    @changes ||= entries.group_by { [it.request_id || it.id, it.item_type, it.item_id] }.values.map { Change.new(entries: it) }
  end

  # @return [Integer, nil] what to pass as before for the next page, or nil on the last one
  def next_page
    last = entries.last
    last.id if @more
  end

  # @return [String, nil] the linked record's name, or nil if it has been deleted
  def name_of(field, id)
    names.dig(LINKED.fetch(field), id.to_i)
  end

  # @return [Boolean] whether the changed record is still on PlaceCal
  def item_exists?(change)
    names.fetch(change.item_type.constantize).key?(change.item_id)
  end

  # @return [String, nil] the changed record's name now, or the last one logged if it has been deleted
  def item_name(change)
    names.dig(change.item_type.constantize, change.item_id) || change.entries.filter_map { it.object_changes['name']&.compact&.last }.first
  end

  private

  def entries
    @entries ||= begin
      *page, extra = @scope.includes(:user).order(id: :desc).limit(PAGE_SIZE + 1).to_a
      @more = page.size == PAGE_SIZE
      @more ? without_split_save(page, extra) : [*page, extra].compact
    end
  end

  # Leaves a save that carries on past the end of the page for the next page, unless it fills this one
  def without_split_save(page, extra)
    whole = page.reject { extra.request_id && it.request_id == extra.request_id }
    whole.presence || page
  end

  def names
    @names ||= ids_by_model.to_h { |model, ids| [model, model.where(id: ids).to_h { |record| [record.id, label(record)] }] }
  end

  def ids_by_model
    ids = Hash.new { |hash, model| hash[model] = [] }
    entries.each do |entry|
      ids[entry.item_type.constantize] << entry.item_id
      entry.object_changes.each do |field, change|
        ids[LINKED[field]].concat(change.is_a?(Hash) ? change.values.flatten : change.compact) if change && LINKED.key?(field)
      end
    end
    ids
  end

  def label(record)
    record.is_a?(User) ? record.log_name : record.name
  end
end
