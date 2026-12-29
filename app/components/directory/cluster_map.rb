# frozen_string_literal: true

# Map of partner locations, grouped into clusters. Fills the height of its parent.
class Components::Directory::ClusterMap < Components::Directory::Base
  prop :locations, _Interface(:each)

  def view_template
    div(
      class: 'h-full',
      role: 'region',
      aria_label: t('components.map.directory'),
      data: {
        controller: 'cluster-map',
        cluster_map_markers_value: @locations.to_json,
        cluster_map_style_url_value: '/map-styles/pink.json',
        cluster_map_labels_value: labels.to_json
      }
    )
  end

  private

  def labels
    {
      zoomIn: t('components.map.zoom_in'),
      zoomOut: t('components.map.zoom_out'),
      clusterOne: t('components.map.cluster.one'),
      clusterOther: t('components.map.cluster.other')
    }
  end
end
