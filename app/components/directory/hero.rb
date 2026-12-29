# frozen_string_literal: true

class Components::Directory::Hero < Components::Directory::Base
  prop :title, String
  prop :subtitle, _Nilable(String), default: nil
  prop :search_path, _Nilable(String), default: nil
  prop :partner_locations, _Interface(:each), default: -> { [] }
  prop :jump_neighbourhoods, _Interface(:each), default: -> { [] }

  def view_template
    section(class: 'bg-foreground text-background py-10 lg:py-14') do
      div(class: 'container-public') do
        div(class: 'lg:grid lg:grid-cols-sidebar-lg lg:gap-8') do
          render_content
          render_map_placeholder
        end
      end
    end
  end

  private

  def render_content
    div(class: 'pb-6 lg:pb-10') do
      h1(class: 'hero-title') { @title }
      UI::Text(as: :div, measure: :prose, spacing: :lg) { @subtitle } if @subtitle
      render_search if @search_path
      render_jump_links
    end
  end

  def render_search
    UI::SearchBar(action: @search_path, tone: :light, width: :lg,
                  placeholder: t('directory.hero.search_placeholder'), button_label: t('directory.hero.search_button'))
  end

  def render_jump_links
    links = jump_links
    return if links.none?

    div(class: 'flex items-center gap-6 mt-6 flex-wrap') do
      span(class: 'text-sm') { t('directory.hero.jump_to') }
      links.each do |link|
        a(href: partners_path(neighbourhood: link[:neighbourhood_id]),
          class: 'font-bold text-detail text-inherit no-underline hover:underline hover:decoration-primary') { link[:name] }
      end
    end
  end

  # Each jump link points at the partners directory filtered to that place,
  # labelled with the neighbourhood name.
  def jump_links
    @jump_neighbourhoods.map do |neighbourhood|
      { name: neighbourhood.name, neighbourhood_id: neighbourhood.id }
    end
  end

  def render_map_placeholder
    div(class: 'hidden lg:block') do
      if @partner_locations.any?
        div(
          class: 'rounded-card overflow-hidden h-full',
          role: 'region',
          aria_label: t('components.map.directory'),
          data: {
            controller: 'cluster-map',
            cluster_map_markers_value: @partner_locations.to_json,
            cluster_map_style_url_value: '/map-styles/pink.json',
            cluster_map_labels_value: {
              zoomIn: t('components.map.zoom_in'),
              zoomOut: t('components.map.zoom_out'),
              pan: {
                up: t('components.map.pan_up'),
                down: t('components.map.pan_down'),
                left: t('components.map.pan_left'),
                right: t('components.map.pan_right')
              },
              clusterOne: t('components.map.cluster.one'),
              clusterOther: t('components.map.cluster.other')
            }.to_json
          }
        )
      else
        div(class: 'bg-primary/20 rounded-tl-card h-full min-h-(--height-map-lg) flex items-center justify-center') do
          div(class: 'text-foreground/40 text-sm font-bold') { t('directory.map_coming_soon') }
        end
      end
    end
  end
end
