# frozen_string_literal: true

# The change log tab on a partner, calendar, user or site's edit page
class Components::Admin::ChangeLogTab < Components::Admin::Base
  include Phlex::Rails::Helpers::L

  prop :form, ActionView::Helpers::FormBuilder

  def view_template
    log = ChangeLogQuery.new(ChangeLogEntry.for_record(record))

    h2(class: 'text-lg font-bold mb-1 flex items-center gap-2') do
      icon(:clock, size: '5')
      plain t('admin.change_log.title')
    end
    p(class: 'text-sm text-gray-600') { created_text }
    p(class: 'text-sm text-gray-600 mb-4') { t('admin.change_log.kept') }
    ChangeList(log:)
    p(class: 'text-sm text-gray-600 mt-4') { t('admin.change_log.latest_only', count: ChangeLogQuery::PAGE_SIZE) } if log.next_page
  end

  private

  def record = @form.object

  def created_text
    date = l(record.created_at.to_date, format: :long_running)
    creator = ChangeLogEntry.for_record(record).find_by(event: 'create')&.user
    creator ? t('admin.change_log.created_by', date:, name: creator.log_name) : t('admin.change_log.created', date:)
  end
end
