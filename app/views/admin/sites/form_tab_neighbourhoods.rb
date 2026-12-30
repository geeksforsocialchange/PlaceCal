# frozen_string_literal: true

class Views::Admin::Sites::FormTabNeighbourhoods < Views::Admin::Base
  prop :form, ActionView::Helpers::FormBuilder, reader: :private

  def view_template
    SectionHeader(
      title: Neighbourhood.model_name.human(count: 2),
      description: t('admin.sites.sections.neighbourhoods_description')
    )

    div(class: 'grid grid-cols-1 lg:grid-cols-2 gap-6') do
      render_neighbourhoods_card
      render_display_level_card
    end
  end

  private

  def render_neighbourhoods_card
    FormCard(
      icon: :neighbourhood,
      title: Neighbourhood.model_name.human(count: 2),
      description: t('admin.sites.sections.site_neighbourhoods_description'),
      fit_height: true
    ) do
      if policy(form.object).permitted_attributes.include?(:sites_neighbourhoods)
        NestedForm(form:, association: :sites_neighbourhoods,
                   add_text: t('admin.actions.add_model', model: Neighbourhood.model_name.human.downcase)) do |neighbourhood|
          render Views::Admin::Sites::SitesNeighbourhoodFields.new(form: neighbourhood)
        end
      else
        ItemBadgeList(
          items: form.object.neighbourhoods,
          icon_name: :map_pin,
          icon_color: 'bg-sky-100 text-sky-600',
          link_path: :admin_neighbourhood_path,
          empty_text: t('admin.empty.no_items', items: Neighbourhood.model_name.human(count: 2).downcase)
        )
      end
    end
  end

  def render_display_level_card
    FormCard(
      icon: :zoom,
      title: t('admin.sites.sections.display_level'),
      description: t('admin.sites.sections.display_level_description'),
      fit_height: true
    ) do
      RadioCardGroup(
        form:,
        attribute: :badge_zoom_level,
        values: Site.badge_zoom_level.values
      )
    end
  end
end
