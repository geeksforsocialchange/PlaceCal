# frozen_string_literal: true

class CreateChangeLogEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :change_log_entries do |t|
      t.string :item_type, null: false
      t.bigint :item_id, null: false
      t.string :event, null: false
      t.bigint :whodunnit
      t.boolean :names_removed, null: false, default: false
      t.string :request_id
      t.jsonb :object_changes, null: false, default: {}
      t.datetime :created_at, null: false

      t.index %i[item_type item_id created_at], name: 'index_change_log_entries_on_item'
      t.index :created_at
    end
  end
end
