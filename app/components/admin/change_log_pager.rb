# frozen_string_literal: true

# Links to the newer and older pages of a change log
class Components::Admin::ChangeLogPager < Components::Admin::Base
  prop :log, ChangeLogQuery
  # Called with before: or after:, returns the page's address
  prop :path, _Callable
  prop :frame, _Nilable(String)

  def view_template
    newer = @log.newer_page
    older = @log.older_page
    return unless newer || older

    nav(class: 'flex gap-2 mt-4', aria_label: t('admin.change_log.pages')) do
      page_link(t('admin.change_log.newer'), after: newer) if newer
      page_link(t('admin.change_log.older'), before: older) if older
    end
  end

  private

  def page_link(label, **page)
    link_to label, @path.call(**page), class: 'btn btn-sm', data: { turbo_frame: @frame }
  end
end
