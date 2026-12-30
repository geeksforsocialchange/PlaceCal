# frozen_string_literal: true

# config/initializers/kramdown.rb

module Kramdown
  module Converter
    class Html
      include ActionView::Helpers::AssetTagHelper

      def convert_img(element, _indent)
        attrs = element.attr.dup
        link = attrs.delete 'src'
        image_tag ActionController::Base.helpers.asset_path(link), attrs
      rescue Propshaft::MissingAssetError
        # Not one of our own images, so keep the address as typed.
        "<img#{html_attributes(element.attr)} />"
      end
    end
  end
end
