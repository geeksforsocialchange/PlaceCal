# frozen_string_literal: true

module MapHelper
  def args_for_map(map_points, style_mode, compact_mode, directory_mode: false)
    data_for_markers = map_points.dup.compact.map do |mrkr|
      {}.tap do |pin|
        pin[:position] = [mrkr[:lat], mrkr[:lon]]
        pin[:anchor] = if mrkr[:id]
                         link_to(mrkr[:name], partner_path(mrkr[:id]), data: { turbo_frame: '_top', turbo_action: 'replace' })
                       elsif directory_mode && mrkr[:url]
                         link_to(mrkr[:name], mrkr[:url])
                       end
        pin[:label] = mrkr[:name] if mrkr[:name].present?
      end
    end

    # payload
    {
      center: center(data_for_markers),
      zoom: 16,
      iconUrl: image_path('icons/map/map-marker.png'),
      shadowUrl: image_path('icons/map/map-shadow.png'),
      markers: directory_mode ? data_for_markers : group_colocated_markers(data_for_markers),
      styleUrl: directory_mode ? '/map-styles/pink.json' : map_style_url,
      styleClass: directory_mode ? [] : map_style_class(data_for_markers, style_mode, compact_mode),
      zoomIn: t('components.map.zoom_in'),
      zoomOut: t('components.map.zoom_out'),
      clusterOne: t('components.map.cluster.one'),
      clusterOther: t('components.map.cluster.other')
    }.to_json.html_safe
  end

  # :multiple or :single, from the style asked for or else the number of points.
  def map_layout(points, style_mode)
    style_mode == :multi || (style_mode != :single && points.compact.length > 1) ? :multiple : :single
  end

  SINGLE_CLASSES = %w[border-5 border-rules rounded-card overflow-hidden z-0].freeze
  # A multi-point map keeps its full height even when compact.
  MULTIPLE_CLASSES = %w[h-(--height-map-full)].freeze

  private

  def map_style_class(points, style_mode, compact_mode)
    multiple = map_layout(points, style_mode) == :multiple
    # One class per entry: the leaflet controller adds them with classList.add.
    out = multiple ? MULTIPLE_CLASSES.dup : SINGLE_CLASSES.dup
    out << 'h-(--height-map-compact)' if compact_mode && !multiple
    out
  end

  def group_colocated_markers(markers)
    markers.group_by { |m| m[:position] }.map do |position, group|
      next group.first if group.length == 1

      anchors = group.filter_map { |m| m[:anchor] }
      labels = group.filter_map { |m| m[:label] }
      merged = { position: }
      merged[:anchor] = safe_join(anchors, tag.br) if anchors.any?
      merged[:label] = labels.join(', ') if labels.any?
      merged
    end
  end

  def center(marker_data)
    return false if marker_data.blank?
    return marker_data.first[:position] if marker_data.length == 1

    [
      marker_data.sum { |p| p[:position][0] } / marker_data.length,
      marker_data.sum { |p| p[:position][1] } / marker_data.length
    ]
  end

  # Returns the URL to a themed MapLibre style JSON file
  # Uses OpenFreeMap vector tiles with custom colors matching site themes
  def map_style_url
    # The request's theme resolves the style name. The directory and sites
    # with an unregistered theme fall back to pink.
    style_name = Current.theme.map_style_name || 'pink'

    # A style ships either in core's public/map-styles or, for extensions, as
    # an asset at map-styles/<name>.json (e.g. app/assets/builds/map-styles/).
    # Fall back to pink if neither exists.
    return "/map-styles/#{style_name}.json" if Rails.public_path.join('map-styles', "#{style_name}.json").exist?

    asset = Rails.application.assets&.resolver&.resolve("map-styles/#{style_name}.json")
    asset || '/map-styles/pink.json'
  end
end
