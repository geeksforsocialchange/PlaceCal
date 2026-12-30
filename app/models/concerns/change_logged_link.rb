# frozen_string_literal: true

# For join models: logs the link in the change log of the records it joins.
# Including models define change_log_links, an array of [owner, field, column holding the linked id].
module ChangeLoggedLink
  extend ActiveSupport::Concern

  included do
    after_create { log_links('added') }
    after_update :log_moved_links
    after_destroy { log_links('removed') }
  end

  private

  def log_links(direction)
    change_log_links.each do |owner, field, column|
      next if owner.nil? || going_with?(owner)

      ChangeLogEntry.log!(owner, field, { direction => [self[column]] })
    end
  end

  # A form can point an existing link at something else
  def log_moved_links
    change_log_links.each do |owner, field, column|
      next unless owner && saved_change_to_attribute?(column)

      ChangeLogEntry.log!(owner, field, { 'removed' => [attribute_before_last_save(column)], 'added' => [self[column]] })
    end
  end

  # Deleting a record deletes its links, which its own "deleted" entry already covers
  def going_with?(owner)
    destroyed_by_association && owner.is_a?(destroyed_by_association.active_record)
  end
end
