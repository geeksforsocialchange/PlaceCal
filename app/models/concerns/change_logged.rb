# frozen_string_literal: true

# Records who created, changed and deleted a model's records, as ChangeLogEntry rows written by PaperTrail.
module ChangeLogged
  extend ActiveSupport::Concern

  included do
    class_attribute :change_log_values, instance_writer: false, default: []
  end

  class_methods do
    # @param values [Array<Symbol>] fields whose old and new values are kept. Leave out anything that can hold personal details
    # @param skip [Array<Symbol>] fields that change without anyone editing them, which aren't logged
    def change_logged(values:, skip: [])
      self.change_log_values = values.map(&:to_s)
      has_paper_trail versions: { name: :change_log_entries, class_name: 'ChangeLogEntry' }, version: :change_log_version,
                      on: %i[create update destroy], skip: skip + %i[id created_at updated_at],
                      limit: nil, synchronize_version_creation_timestamp: false
    end
  end
end
