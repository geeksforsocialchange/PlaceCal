# frozen_string_literal: true

class Views::Admin::Calendars::FormTabSettings < Views::Admin::Base
  prop :form, ActionView::Helpers::FormBuilder, reader: :private

  def view_template
    calendar = form.object

    ChangeLogSection(record: calendar)

    DangerZone(
      title: t('admin.actions.delete_model', model: Calendar.model_name.human.downcase),
      description: t('admin.calendars.danger_zone.delete_description', count: calendar.events.count),
      button_text: t('admin.actions.delete_model', model: Calendar.model_name.human),
      button_path: admin_calendar_path(calendar),
      confirm: t('admin.confirm.delete_with_count',
                 model: Calendar.model_name.human.downcase,
                 count: calendar.events.count,
                 items: ::Event.model_name.human(count: 2).downcase)
    )
  end
end
