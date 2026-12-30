# frozen_string_literal: true

class EventImageUploader < DefaultUploader
  include WebpVersions

  EXTENSIONS = { 'image/jpeg' => 'jpg', 'image/png' => 'png', 'image/gif' => 'gif', 'image/webp' => 'webp' }.freeze

  process resize_to_fit: [1200, 1200]

  # Sized for the event page's side column
  webp_versions standard: [420, 840], retina: [840, 1200]

  # Checked by content, since source URLs often have no extension (Eventbrite's end in a date)
  def content_type_allowlist
    EXTENSIONS.keys
  end

  # CarrierWave refuses a file whose name doesn't end in an allowed type's extension, so name it by its content
  def cache!(new_file = file)
    source = CarrierWave::SanitizedFile.new(new_file)
    type = source.content_type
    return super if !EXTENSIONS.key?(type) || Marcel::MimeType.for(name: source.filename) == type

    super({ tempfile: new_file, filename: "image.#{EXTENSIONS[type]}", content_type: type })
  end

  # A new name per download, so a changed image isn't served from the browser's cache
  def filename
    stored_name
  end

  private

  # Not @filename: CarrierWave sets that to the source's name while caching
  def stored_name
    @stored_name ||= "#{SecureRandom.hex(8)}.#{EXTENSIONS.fetch(file.content_type, 'jpg')}"
  end
end
