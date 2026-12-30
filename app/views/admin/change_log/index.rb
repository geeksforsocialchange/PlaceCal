# frozen_string_literal: true

class Views::Admin::ChangeLog::Index < Views::Admin::Base
  prop :log, ChangeLogQuery, reader: :private
  prop :deleted, _Boolean, reader: :private

  def view_template
    content_for(:title) { t('admin.change_log.title') }

    h1(class: 'text-2xl font-semibold') { t('admin.change_log.title') }
    p(class: 'text-gray-600 mt-1 mb-6') { t('admin.change_log.description') }

    nav(class: 'flex gap-2 mb-4', aria_label: t('admin.change_log.filter')) do
      filter_link(t('admin.change_log.all'), admin_change_log_path, active: !deleted)
      filter_link(t('admin.change_log.deleted_only'), admin_change_log_path(deleted: 1), active: deleted)
    end

    div(class: 'bg-base-100 border border-base-300 rounded-xl px-6 py-2') { ChangeList(log:, show_item: true) }

    return unless log.next_page

    link_to t('admin.change_log.older'), admin_change_log_path(before: log.next_page, deleted: deleted ? 1 : nil), class: 'btn btn-sm mt-4'
  end

  private

  def filter_link(label, path, active:)
    link_to label, path, class: "btn btn-sm #{'btn-neutral' if active}", aria: { current: ('page' if active) }
  end
end
