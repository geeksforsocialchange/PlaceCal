# frozen_string_literal: true

# The change log on a partner, calendar, user or site's settings tab
class Components::Admin::ChangeLogSection < Components::Admin::Base
  include Phlex::Rails::Helpers::L

  FRAME = 'change-log'

  prop :record, ApplicationRecord

  register_element :turbo_frame
  register_value_helper :params

  def view_template
    section(class: 'mb-8', aria_labelledby: 'change-log-title') do
      h2(id: 'change-log-title', class: 'text-lg font-bold mb-1') { t('admin.change_log.title') }
      p(class: 'text-sm text-gray-600 mb-3') { "#{created_text}. #{t("admin.change_log.kept.#{@record.is_a?(User) ? 'user' : 'other'}")}" }
      # A frame, so that turning the page keeps unsaved changes in the form around it
      turbo_frame(id: FRAME, target: '_top', class: 'block') { render_page }
    end
  end

  private

  def render_page
    before, after = params.values_at(:before, :after).map { it.presence&.to_i }
    log = ChangeLogQuery.new(ChangeLogEntry.for_record(@record), before:, after:)

    # Focusable so that it can be scrolled from the keyboard, and focused when the page is turned
    div(class: 'max-h-80 overflow-y-auto border border-base-300 rounded-lg px-3', tabindex: 0, role: 'group',
        aria_labelledby: 'change-log-title', autofocus: (before || after).present?) do
      ChangeList(log:)
    end
    ChangeLogPager(log:, frame: FRAME, path: ->(**page) { public_send(:"edit_admin_#{@record.model_name.singular}_path", @record, **page) })
  end

  def created_text
    date = l(@record.created_at.to_date, format: :long_running)
    creator = @record.is_a?(User) ? @record.invited_by : ChangeLogEntry.for_record(@record).find_by(event: 'create')&.user
    creator ? t('admin.change_log.created_by', date:, name: creator.log_name) : t('admin.change_log.created', date:)
  end
end
