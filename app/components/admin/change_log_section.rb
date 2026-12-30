# frozen_string_literal: true

# The change log on a partner, calendar, user or site's settings tab
class Components::Admin::ChangeLogSection < Components::Admin::Base
  include Phlex::Rails::Helpers::L

  prop :record, ApplicationRecord

  def view_template
    log = ChangeLogQuery.new(ChangeLogEntry.for_record(@record))

    section(class: 'mb-8', aria_labelledby: 'change-log-title') do
      h2(id: 'change-log-title', class: 'text-lg font-bold mb-1') { t('admin.change_log.title') }
      p(class: 'text-sm text-gray-600 mb-3') { "#{created_text}. #{t("admin.change_log.kept.#{@record.is_a?(User) ? 'user' : 'other'}")}" }
      # Focusable so that it can be scrolled from the keyboard
      div(class: 'max-h-80 overflow-y-auto border border-base-300 rounded-lg px-3', tabindex: 0, role: 'group', aria_labelledby: 'change-log-title') do
        ChangeList(log:)
      end
      p(class: 'text-sm text-gray-600 mt-2') { t('admin.change_log.latest_only', count: ChangeLogQuery::PAGE_SIZE) } if log.next_page
    end
  end

  private

  def created_text
    date = l(@record.created_at.to_date, format: :long_running)
    creator = @record.is_a?(User) ? @record.invited_by : ChangeLogEntry.for_record(@record).find_by(event: 'create')&.user
    creator ? t('admin.change_log.created_by', date:, name: creator.log_name) : t('admin.change_log.created', date:)
  end
end
