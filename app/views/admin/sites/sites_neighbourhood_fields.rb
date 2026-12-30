# frozen_string_literal: true

class Views::Admin::Sites::SitesNeighbourhoodFields < Views::Admin::Base
  prop :form, ActionView::Helpers::FormBuilder, reader: :private

  def view_template
    neighbourhood = form.object.neighbourhood
    if neighbourhood.present?
      NeighbourhoodCard(neighbourhood:, show_header: false, show_remove: true, form:) do
        render_legacy_warning if neighbourhood.legacy_neighbourhood?
      end
    else
      CascadingNeighbourhoodFields(
        form:,
        show_remove: true,
        title: t('admin.cascading_neighbourhood.new_neighbourhood')
      )
    end
  end

  private

  def render_legacy_warning
    div(role: 'alert', class: 'alert alert-warning py-2') do
      raw icon(:warning, size: '5', css_class: 'shrink-0 stroke-current')
      span(class: 'text-sm') { t('admin.sites.neighbourhoods.legacy_warning') }
    end
  end
end
