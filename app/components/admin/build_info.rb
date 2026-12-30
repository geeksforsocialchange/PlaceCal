# frozen_string_literal: true

class Components::Admin::BuildInfo < Components::Admin::Base
  def view_template
    div(class: 'px-5 mt-8 text-xs text-gray-600 flex items-center gap-1') do
      icon(:code, size: '3')
      plain "#{t('admin.leftbar.build')}: "
      code(class: 'font-mono') do
        link_to(
          AppVersion.label(fallback: 'dev'),
          AppVersion.url,
          class: 'text-placecal-teal-dark underline hover:no-underline'
        )
      end
    end
  end
end
