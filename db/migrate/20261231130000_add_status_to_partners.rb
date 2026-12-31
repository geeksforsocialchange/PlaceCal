# frozen_string_literal: true

class AddStatusToPartners < ActiveRecord::Migration[8.1]
  def change
    add_column :partners, :status, :string, null: false, default: 'active'
  end
end
