# frozen_string_literal: true

# == Schema Information
#
# Table name: partners
#
#  id                      :bigint           not null, primary key
#  accessibility_info      :text
#  accessibility_info_html :string
#  admin_email             :string
#  admin_name              :string
#  booking_info            :text
#  calendar_email          :string
#  calendar_name           :string
#  calendar_phone          :string
#  can_be_assigned_events  :boolean          default(TRUE), not null
#  description             :text
#  description_html        :string
#  hidden                  :boolean          default(FALSE), not null
#  hidden_reason           :text
#  hidden_reason_html      :string
#  image                   :string
#  is_a_place              :boolean          default(FALSE), not null
#  name                    :string           not null
#  opening_times           :jsonb
#  partner_email           :string
#  partner_name            :string
#  partner_phone           :string
#  public_email            :string
#  public_name             :string
#  public_phone            :string
#  slug                    :string
#  social_links            :jsonb            not null
#  summary                 :string
#  summary_html            :string
#  url                     :string
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  address_id              :bigint
#  hidden_blame_id         :integer
#  parent_id               :bigint
#
# Indexes
#
#  index_partners_hidden         (hidden)
#  index_partners_lower_name_    (lower((name)::text)) UNIQUE
#  index_partners_on_address_id  (address_id)
#  index_partners_on_parent_id   (parent_id)
#  index_partners_on_slug        (slug) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (address_id => addresses.id)
#  fk_rails_...  (parent_id => partners.id)
#
class Partner < ApplicationRecord
  # ==== Includes / Extends ====
  include ChangeLogged
  include Validation
  include PartnerJsonLd
  include Permalinkable
  extend FriendlyId
  include HtmlRenderCache
  include SlugRetainable

  # Dropped in a later release, so a rollback keeps the data the social_links backfill came from
  self.ignored_columns += %w[facebook_link instagram_handle twitter_handle]

  # ==== Constants ====

  MAX_CATEGORIES = 3
  OPENING_TIMES_DAY = %r{\Ahttps?://schema\.org/(Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday)\z}
  NEIGHBOURHOOD_UNIT_RANK = %w[ward district county region].freeze
  MAX_SOCIAL_LINKS = 10

  # hidden_reason used when a partner is created unlisted pending email
  # verification — the only hide that #verify! is allowed to lift
  VERIFICATION_HOLD_REASON = 'Awaiting verification'

  # ==== Attributes ====
  # Columns marked (nullable) have no NOT NULL constraint in the DB.
  attribute :accessibility_info,      :text                        # nullable
  attribute :accessibility_info_html, :string                      # nullable, populated by HtmlRenderCache
  attribute :admin_email,             :string                      # nullable
  attribute :admin_name,              :string                      # nullable
  attribute :booking_info,            :text                        # nullable
  attribute :calendar_email,          :string                      # nullable
  attribute :calendar_name,           :string                      # nullable
  attribute :calendar_phone,          :string                      # nullable
  attribute :can_be_assigned_events,  :boolean, default: true      # NOT NULL
  attribute :description,             :text                        # nullable
  attribute :description_html,        :string                      # nullable, populated by HtmlRenderCache
  attribute :hidden,                  :boolean, default: false     # NOT NULL
  attribute :hidden_blame_id,         :integer                     # nullable
  attribute :hidden_reason,           :text                        # nullable
  attribute :hidden_reason_html,      :string                      # nullable, populated by HtmlRenderCache
  # image -- managed by CarrierWave, attribute declaration skipped
  attribute :info_confirmed_at,       :datetime                    # nullable, written by the digest confirm link
  attribute :info_confirmed_source,   :string                      # nullable
  attribute :is_a_place,              :boolean, default: false     # NOT NULL
  attribute :name,                    :string                      # NOT NULL
  attribute :opening_times,           :json                        # nullable — Array<Hash{dayOfWeek, opens, closes}>, schema.org OpeningHoursSpecification
  attribute :parent_id,               :integer, limit: 8           # nullable
  attribute :partner_email,           :string                      # nullable
  attribute :partner_name,            :string                      # nullable
  attribute :partner_phone,           :string                      # nullable
  attribute :public_email,            :string                      # nullable
  attribute :public_name,             :string                      # nullable
  attribute :public_phone,            :string                      # nullable
  attribute :slug,                    :string                      # nullable
  attribute :social_links,            :jsonb, default: -> { [] }   # NOT NULL, Array<String> of profile URLs in the partner's order
  attribute :summary,                 :string                      # nullable
  attribute :summary_html,            :string                      # nullable, populated by HtmlRenderCache
  attribute :url,                     :string                      # nullable
  attribute :verification_invite_email,   :string                  # nullable
  attribute :verification_invite_sent_at, :datetime                # nullable
  attribute :verified_at,                 :datetime                # nullable

  attr_accessor :accessed_by_user

  # Virtual: consent provenance chosen on the creation form; written to
  # partner_consents by the controller after save
  attr_accessor :consent_basis

  friendly_id :name, use: :slugged

  html_render_cache :description
  html_render_cache :summary
  html_render_cache :accessibility_info
  html_render_cache :hidden_reason

  auto_strip_attributes :name, :summary, :url, :public_phone, :public_email
  # People paste addresses without https://, so add it rather than reject them
  normalizes :social_links, with: lambda { |links|
    Array.wrap(links).map { it.to_s.strip }.compact_blank.map { it.match?(%r{\A[a-z][a-z\d+.-]*://}i) ? it : "https://#{it}" }.uniq
  }
  permalink_resource 'partners'

  change_logged values: %i[name slug hidden can_be_assigned_events is_a_place parent_id],
                skip: %i[accessibility_info_html description_html hidden_reason_html summary_html hidden_blame_id]

  # ==== Associations ====
  has_many :partners_users, dependent: :destroy
  has_many :users, through: :partners_users, dependent: :destroy
  has_many :calendars, foreign_key: :organiser_id, dependent: :destroy, inverse_of: :organiser
  has_many :events, foreign_key: :organiser_id, dependent: :destroy, inverse_of: :organiser
  has_many :hosted_calendars, class_name: 'Calendar', foreign_key: :place_id, dependent: :nullify, inverse_of: :place
  has_many :hosted_events, class_name: 'Event', foreign_key: :place_id, dependent: :nullify, inverse_of: :place
  belongs_to :address, optional: true
  belongs_to :info_confirmed_by, class_name: 'User', optional: true

  # Append-only; delete_all bypasses PartnerConsent's read-only guard when
  # the partner itself is erased
  has_many :partner_consents, dependent: :delete_all

  has_many :partner_tags, dependent: :destroy
  has_many :tags, through: :partner_tags, dependent: :destroy
  has_many :categories, through: :partner_tags, source: :tag, class_name: 'Category', dependent: :destroy
  has_many :facilities, through: :partner_tags, source: :tag, class_name: 'Facility', dependent: :destroy
  has_many :partnerships, through: :partner_tags, source: :tag, class_name: 'Partnership', dependent: :destroy

  has_many :service_areas, dependent: :destroy, before_remove: :check_remove_service_area
  has_many :service_area_neighbourhoods,
           through: :service_areas,
           source: :neighbourhood,
           class_name: 'Neighbourhood'

  has_many :article_partners, dependent: :destroy
  has_many :articles, through: :article_partners

  belongs_to :parent, class_name: 'Partner', optional: true, inverse_of: :children
  has_many :children, class_name: 'Partner', foreign_key: :parent_id, inverse_of: :parent, dependent: :nullify

  accepts_nested_attributes_for :calendars, allow_destroy: true

  # If any of the address formfields are present we attempt to create an address
  # this will trigger the validation
  accepts_nested_attributes_for :address, reject_if: lambda { |c|
    [c[:city],
     c[:postcode],
     c[:street_address],
     c[:street_address2],
     c[:street_address3]].all?(&:blank?)
  }

  # An untouched "New Service Area" picker row submits a blank neighbourhood_id;
  # without reject_if it becomes an invalid ServiceArea that also fails
  # check_neighbourhood_access for non-root admins (issue #3356).
  # NB: the form always submits _destroy ("false" for kept rows), so the flag
  # must be cast, not blank?-checked
  accepts_nested_attributes_for :service_areas, allow_destroy: true, reject_if: lambda { |sa|
    sa[:neighbourhood_id].blank? && !ActiveRecord::Type::Boolean.new.cast(sa[:_destroy])
  }

  # ==== Uploaders ====
  mount_uploader :image, ImageUploader

  # ==== Validations ====
  validates :name,
            presence: true,
            uniqueness: { case_sensitive: false },
            length: {
              minimum: 5,
              too_short: 'must be at least 5 characters long'
            }
  validates :summary,
            length: {
              maximum: 200,
              too_long: 'maxmimum length is 200 characters'
            }
  validates :summary,
            presence: {
              if: ->(p) { p.description.present? },
              message: 'cannot have a description without a summary'
            }
  validates :url,
            format: { with: URL_REGEX, message: 'is invalid' },
            allow_blank: true
  validates :social_links, length: { maximum: MAX_SOCIAL_LINKS }
  validates :public_phone, :partner_phone,
            format: { with: UK_NUMBER_REGEX, message: 'invalid phone number' },
            allow_blank: true
  validates :public_email, :partner_email,
            format: { with: EMAIL_REGEX, message: 'invalid email address' },
            allow_blank: true
  validates :slug, uniqueness: true

  validates_associated :service_areas
  validates_associated :address

  validate :check_neighbourhood_access
  validate :neighbourhood_admin_address_access, on: %i[create update]
  validate :must_have_address_or_service_area
  validate :social_links_are_web_addresses
  validate :opening_times_is_json_or_nil
  validate :opening_times_are_valid
  validate :three_or_less_category_tags
  validate :partnership_admins_must_add_partnership, on: %i[create]
  validate :must_give_reason_to_hide
  validate :must_record_who_has_hidden

  # ==== Scopes ====
  scope :visible, -> { where(hidden: false) }
  scope :recently_updated, -> { order(updated_at: desc) }

  # only select partners that have addresses
  scope :with_address, lambda {
    where.not(address_id: nil)
  }

  # ==== Delegates ====
  delegate :neighbourhood_id, to: :address, allow_nil: true

  # ==== Callbacks ====
  before_destroy :log_unlinked_records, prepend: true
  before_destroy :check_not_default_venue, prepend: true
  after_destroy :destroy_unshared_address
  after_commit :refresh_neighbourhood_partners_count

  # ==== Class methods ====

  # Find a place-partner whose name matches one of the address street lines.
  # @param address [Address] the address to match against
  # @return [Partner, nil]
  def self.matching_venue_for(address)
    return unless address&.street_lines&.any? && address&.postcode

    Partner.visible.left_joins(:address)
           .find_by(
             'can_be_assigned_events AND '\
             'lower(name) IN (:components) AND '\
             'lower(addresses.postcode) = (:postcode)',
             components: address.street_lines.map(&:downcase),
             postcode: address.postcode.downcase
           )
  end

  # ==== Instance methods ====

  # Records that a partner admin has confirmed the listing is up to date
  # (the digest's confirm button — #3256). Surfaced in the admin partner
  # index as a staleness indicator.
  #
  # @param by [User]
  # @param source [String] e.g. 'digest_link'
  def confirm_information!(by:, source:)
    # No validations: an old listing that no longer validates can still be confirmed
    update_columns(info_confirmed_at: Time.current, # rubocop:disable Rails/SkipsModelValidations
                   info_confirmed_by_id: by.id,
                   info_confirmed_source: source)
  end

  # The verify-before-visible flow (#3256 phase 5): clicking the signed
  # link in the verification email publishes the partner and writes the
  # consent record in one step. A partner hidden by a moderator for any
  # other reason stays hidden — verification records consent but must not
  # override moderation. Locked so two rapid clicks can't double-record.
  def verify!
    with_lock do
      break if verified_at

      if !hidden || hidden_reason == VERIFICATION_HOLD_REASON
        # Empty string, not nil: HtmlRenderCache can't render nil markdown
        assign_attributes(verified_at: Time.current, hidden: false, hidden_reason: '', hidden_blame_id: nil)
      else
        assign_attributes(verified_at: Time.current)
      end
      save!(validate: false)
      partner_consents.create!(basis: 'verified_by_email')
    end
  end

  # @return [String, nil] best contact address for the verification invite
  def verification_contact_email
    partner_email.presence || public_email.presence || admin_email.presence
  end

  # @return [Array<Integer>] this partner's id and its visible children's ids
  def self_and_child_ids
    [id, *children.visible.ids]
  end

  # @return [Array<Neighbourhood>] unique neighbourhoods from address + service areas
  def neighbourhoods
    arr = []
    arr << address.neighbourhood if address&.neighbourhood
    arr << service_areas&.map(&:neighbourhood) if service_areas
    arr.flatten.uniq
  end

  def to_s
    name
  end

  def location_name
    return address.neighbourhood.name if address&.neighbourhood
    return address.postcode if address&.postcode.present?

    best = service_area_neighbourhoods
           .select { |n| NEIGHBOURHOOD_UNIT_RANK.include?(n.unit) }
           .min_by { |n| NEIGHBOURHOOD_UNIT_RANK.index(n.unit) }
    best&.name
  end

  # @return [Boolean] whether FriendlyId should generate a new slug
  def should_generate_new_friendly_id?
    slug.blank?
  end

  # @return [Boolean]
  def service_areas?
    service_areas.any?
  end

  # Whether the current user is allowed to remove this partner's address.
  # @param user [User, nil]
  # @return [Boolean]
  def can_clear_address?(user = nil)
    return false if address.blank? || address.missing_values?
    return false if service_areas.empty?

    return false if user.blank?
    return true if user.root?
    return true if user.admin_for_partner?(id)

    # must admin for this address specifically
    user_hood_ids = user.owned_neighbourhood_ids
    user_hood_ids.include?(address.neighbourhood_id)
  end

  # Whether the user should see a warning before clearing the address
  # (i.e. their only link to this partner is through its address).
  # @param user [User]
  # @return [Boolean]
  def warn_user_clear_address?(user)
    return false if user.root?
    return false if user.admin_for_partner?(id)

    user_hood_ids = user.owned_neighbourhood_ids
    return true if user_hood_ids.empty?

    sa_hood_ids = service_areas.pluck(:neighbourhood_id)

    any_service_areas = Set.new(user_hood_ids).any?(Set.new(sa_hood_ids))

    # is the only way this user is tied to this partner through the address?
    any_service_areas == false
  end

  # Destroy the partner's address in a transaction.
  # @return [void]
  def clear_address!
    Partner.transaction do
      old_address = address
      update! address_id: nil

      old_address&.destroy
    end
  end

  # @return [Array<SocialLink>] in the partner's order
  def social_profiles
    social_links.map { SocialLink.new(it) }
  end

  # @param platform [Symbol] a SocialLink platform
  # @return [String, nil] the first link on that platform
  def social_link_for(platform)
    social_profiles.find { it.platform == platform }&.url
  end

  # @return [String, nil] CarrierWave image URL
  def logo_url
    image&.url
  end

  # @return [Integer] number of events starting this week
  def events_this_week
    events.find_by_week(Time.zone.today).count
  end

  # @return [String] JSON string of opening times, or "[]" if blank/invalid
  def opening_times_data
    # FIXME: opening_times field is really just a string
    #  even tho we use jsonb as a field type. this should
    #  be corrected to just push raw object data into the
    #  field and let PG deal with it.
    return '[]' if opening_times.blank?
    return '[]' unless valid_json? opening_times

    opening_times
  end

  # @return [Array<Hash>] plain-text slots like { day: "Monday", opens: "9:00am", closes: "5:00pm" }
  def human_readable_opening_times
    return [] if !opening_times || opening_times.length.zero?

    JSON.parse(opening_times).map do |s|
      {
        day: opening_times_day(s),
        opens: Time.zone.parse(s['opens']).strftime('%-l:%M%P'),
        closes: Time.zone.parse(s['closes']).strftime('%-l:%M%P')
      }
    end
  rescue JSON::ParserError
    []
  end

  # @return [Boolean] whether public_phone passes format validation
  def valid_public_phone?
    self.class.validators_on(:public_phone).each do |validator|
      validator.validate_each(self, :public_phone, public_phone)
    end

    errors.blank?
  end

  # @return [Boolean] whether any public contact method is present
  def contactable?
    public_email.present? || public_phone.present? || url.present? || social_links.any?
  end

  # @return [Boolean] whether name passes format/length validation
  def valid_name?
    self.class.validators_on(:name).each do |validator|
      validator.validate_each(self, :name, name)
    end

    errors.blank?
  end

  # @return [Array<Integer>] neighbourhood IDs from address + service areas
  def owned_neighbourhood_ids
    neighbourhood_ids = service_areas.pluck(:neighbourhood_id)
    neighbourhood_ids << address.neighbourhood_id if address&.neighbourhood_id

    neighbourhood_ids
  end

  # @param badge_zoom_level [String] zoom level for badge display
  # @return [String, nil] neighbourhood name appropriate for the site's zoom
  def neighbourhood_name_for_site(badge_zoom_level)
    if service_areas.any?
      if service_areas.many?
        'Various'
      else
        service_areas.first&.neighbourhood&.shortname
      end
    else
      address&.neighbourhood&.name_from_badge_zoom(badge_zoom_level)
    end
  end

  private

  # ==== Private methods ====

  # Deleting a partner clears it from calendars and other partners without running their callbacks
  def log_unlinked_records
    hosted_calendars.each { ChangeLogEntry.log!(it, 'place_id', [id, nil]) unless it.organiser_id == id }
    children.each { ChangeLogEntry.log!(it, 'parent_id', [id, nil]) }
  end

  # Another organiser's calendar that needs a default place would be left invalid without it
  def check_not_default_venue
    names = hosted_calendars.where.not(organiser_id: id).includes(:organiser).select(&:requires_default_location?).map do |calendar|
      I18n.t('activerecord.errors.models.partner.attributes.base.default_venue_calendar',
             calendar: calendar.name, organiser: calendar.organiser&.name)
    end
    return if names.empty?

    errors.add(:base, :default_venue, calendars: names.sort.to_sentence)
    throw :abort
  end

  # Imported events can share the venue's address
  def destroy_unshared_address
    address.destroy if address && !Event.exists?(address_id:)
  end

  def refresh_neighbourhood_partners_count
    # Refresh count for current neighbourhood (via address)
    address&.neighbourhood&.refresh_partners_count!

    # If address_id changed, also refresh the old neighbourhood
    return unless previous_changes.key?('address_id')

    old_address_id = previous_changes['address_id'].first
    return unless old_address_id

    old_address = Address.find_by(id: old_address_id)
    old_address&.neighbourhood&.refresh_partners_count!
  end

  def neighbourhood_admin_address_access
    # we trust that the user who last updated the address has been vetted
    return if address.nil? || (address.present? && !address.changed?)

    # user has privileged access
    return if accessed_by_user.nil? || accessed_by_user.root?

    # access granted based on partner relation not place relation == more trust
    return if accessed_by_user.admin_for_partner?(id)

    if persisted? # It's an update
      errors.add :base, 'Partners cannot have an address outside of your ward.' unless accessed_by_user.assigned_to_postcode?(address&.postcode)

    else # It's an create
      errors.add :base, 'Partners cannot have an address outside of your ward.' unless address.blank? || accessed_by_user.assigned_to_postcode?(address&.postcode)
    end
  end

  def check_neighbourhood_access
    # skip this test if address has not changed
    return if address.present? && !address.changed?

    # skip this test if service areas have not changed
    return if service_areas.none?(&:changed?)

    return if accessed_by_user.nil? || accessed_by_user.root?
    return if accessed_by_user.admin_for_partner?(id)

    partner_service_areas = service_areas&.map(&:neighbourhood_id) || []
    return if address_or_service_areas_in_user_neighbourhoods?(partner_service_areas)

    errors.add :base, 'Partners must have an address or a service area inside your neighbourhood'
  end

  def check_remove_service_area(service_area_to_remove)
    return if accessed_by_user.nil? || accessed_by_user.root?
    return if accessed_by_user.admin_for_partner?(id)

    # Areas marked for destruction in the same form submission are going too
    remaining_service_areas = service_areas
                              .reject { |sa| sa.marked_for_destruction? || sa.neighbourhood_id == service_area_to_remove.neighbourhood_id }
                              .map(&:neighbourhood_id)
    return if address_or_service_areas_in_user_neighbourhoods?(remaining_service_areas)

    errors.add :service_areas, 'Partners must have an address or a service area inside your neighbourhood'
    throw :abort
  end

  def address_or_service_areas_in_user_neighbourhoods?(service_area_neighbourhood_ids)
    return true if accessed_by_user.assigned_to_postcode?(address&.postcode)

    service_area_neighbourhood_ids.any? &&
      Set.new(accessed_by_user.owned_neighbourhood_ids).superset?(Set.new(service_area_neighbourhood_ids))
  end

  def must_have_address_or_service_area
    return if service_areas.any? || address.present?

    errors.add :base, 'Partners must have at least one of service area or address'
  end

  def unix_updated_at
    updated_at.to_time.to_i
  end

  def valid_json?(json)
    JSON.parse(json)
    true
  rescue JSON::ParserError, TypeError => _e
    false
  end

  def social_links_are_web_addresses
    social_links.reject { SocialLink.valid_url?(it) }.each do |link|
      errors.add(:social_links, :not_a_web_address, link:)
    end
  end

  def opening_times_is_json_or_nil
    return if valid_json? opening_times
    return if opening_times.nil?

    errors.add :base, 'Partner.opening_times must be valid json'
  end

  # Checks each slot has a schema.org day, a valid time range and no same-day overlap.
  # Skips blank or unparseable values (handled by #opening_times_is_json_or_nil).
  def opening_times_are_valid
    return if opening_times.blank?
    return unless valid_json? opening_times

    specs = JSON.parse(opening_times)
    return unless specs.is_a?(Array)

    by_day = {}
    has_invalid_range = false
    has_invalid_day = false
    stored_days = stored_opening_times_days

    specs.each do |spec|
      next unless spec.is_a?(Hash)

      has_invalid_day ||= invalid_opening_times_day?(spec['dayOfWeek'], stored_days)
      opens = parse_opening_time(spec['opens'])
      closes = parse_opening_time(spec['closes'])
      next if opens.nil? || closes.nil?

      if closes <= opens
        has_invalid_range = true
        next
      end

      (by_day[opening_times_day(spec)] ||= []) << [opens, closes]
    end

    errors.add(:opening_times, :invalid_day) if has_invalid_day
    errors.add(:opening_times, :end_before_start) if has_invalid_range
    flag_overlapping_opening_times(by_day)
  end

  # @return [Integer, nil] minutes since midnight, or nil if unparseable
  def parse_opening_time(value)
    return nil if value.blank?

    match = value.to_s.match(/\A(\d{1,2}):(\d{2})/)
    return nil unless match

    hours = match[1].to_i
    minutes = match[2].to_i
    return nil if hours > 23 || minutes > 59

    (hours * 60) + minutes
  end

  # Days already stored are grandfathered so legacy values don't block resaves.
  def invalid_opening_times_day?(day, stored_days)
    !OPENING_TIMES_DAY.match?(day.to_s) && stored_days.exclude?(day)
  end

  # @return [Array] dayOfWeek values currently in the database
  def stored_opening_times_days
    stored = opening_times_in_database
    return [] unless stored.is_a?(String) && valid_json?(stored)

    parsed = JSON.parse(stored)
    parsed.is_a?(Array) ? parsed.grep(Hash).pluck('dayOfWeek') : []
  end

  # @return [String] day key for grouping (last URL segment, or "" if absent)
  def opening_times_day(spec)
    spec['dayOfWeek'].to_s.split('/').last.to_s
  end

  def flag_overlapping_opening_times(by_day)
    has_overlap = by_day.each_value.any? do |ranges|
      sorted = ranges.sort_by(&:first)
      sorted.each_cons(2).any? { |(_, prev_close), (next_open, _)| next_open < prev_close }
    end

    errors.add(:opening_times, :overlapping) if has_overlap
  end

  def three_or_less_category_tags
    # we can't just use categories.count here because of STI, on create they won't exist yet
    return if category_ids.count <= MAX_CATEGORIES

    errors.add :categories, "Partners can have a maximum of #{MAX_CATEGORIES} Category tags"
  end

  def partnership_admins_must_add_partnership
    return if accessed_by_user.nil? # HACK: to stop factory breaking tests
    return unless accessed_by_user.partnership_admin?

    if partnership_ids.any?
      accessed_by_user.tags.pluck(:id).each do |t|
        return true if partnership_ids.include? t
      end
    end

    errors.add :base, 'This partner must be a part of your partnership'
  end

  def must_give_reason_to_hide
    return unless hidden
    return if hidden && hidden_reason.present?

    errors.add :base, 'You need to give a reason for hiding a Partner from all public sites, this will help them resolve the issue.'
  end

  def must_record_who_has_hidden
    return unless hidden
    return if hidden && hidden_blame_id.present?

    errors.add :base, 'You must record who has hidden the partner'
  end
end
