class Property < ApplicationRecord
  include Monetizable

  RECIPIENTS = [ "Julio", "Mamá" ].freeze
  validates :income_owner, inclusion: { in: RECIPIENTS }, allow_nil: true
  validates :cleaning_recipient, inclusion: { in: RECIPIENTS }

  CURRENCIES = %w[ PYG USD ].freeze

  # Tipologías del catálogo; el orden es el que muestran los selects.
  PROPERTY_TYPES = %w[ departamento loft cabana quinta casa ].freeze

  # Puntos de referencia de la ciudad, verificados en OpenStreetMap (Nominatim,
  # agosto 2026). Los usan el mapa público y la tarea distances:refresh.
  LANDMARKS = {
    center:    { name: "Plaza de Armas",     latitude: -27.3322663, longitude: -55.8656244, column: :distance_center_km },
    costanera: { name: "Shopping Costanera", latitude: -27.3252685, longitude: -55.8753826, column: :distance_costanera_km }
  }.freeze
  enum :property_type, PROPERTY_TYPES.index_by(&:itself), validate: { allow_nil: true }

  monetize :base_price, :cleaning_fee

  has_secure_token :calendar_token
  has_secure_token :guide_token, length: 32
  validates :arrival_time, :departure_time, format: { with: /\A(?:[01]\d|2[0-3]):[0-5]\d\z/ }
  validates :welcome_lead_minutes, numericality: { only_integer: true, in: 0..180 }
  validates :welcome_locale, inclusion: { in: %w[ es en pt ] }
  validates :welcome_text, length: { maximum: 120 }
  validates :wifi_name, length: { maximum: 40 }

  has_many :bookings, dependent: :restrict_with_error
  has_many :stay_sections, dependent: :destroy
  has_many :screens, dependent: :destroy
  has_many :photos, -> { ordered }, dependent: :destroy
  has_one_attached :airbnb_cover
  has_many :seasonal_rates, dependent: :destroy
  has_many :blocks, dependent: :destroy
  has_many :calendar_sources, dependent: :destroy
  has_many :external_events, through: :calendar_sources
  has_many :property_recommendations, dependent: :destroy
  has_many :guide_entries, through: :property_recommendations
  has_many :reviews, dependent: :destroy
  has_many :property_amenities, dependent: :destroy
  has_many :amenities, through: :property_amenities

  scope :active, -> { where(active: true) }
  scope :accommodating, ->(guests) { where("capacity >= ?", guests.to_i) }
  scope :alphabetically, -> { order(:name) }
  scope :with_attached_photos, -> { preload(photos: { image_attachment: :blob }) }

  before_validation :set_slug, on: :create
  before_validation :normalize_public_listing, if: :will_save_change_to_airbnb_public_url?
  after_save_commit :sync_airbnb_cover_later, if: :airbnb_cover_settings_changed?

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true
  validates :currency, inclusion: { in: CURRENCIES }
  validates :capacity, :min_nights, numericality: { greater_than_or_equal_to: 1 }
  validates :base_price_cents, :cleaning_fee_cents, numericality: { greater_than_or_equal_to: 0 }

  # The golden rule: a property is available for a stay when nothing on the market
  # overlaps it — no active booking, no manual block, no imported external event.
  def available?(check_in, check_out)
    bookings.occupying.overlapping(check_in, check_out).none? &&
      blocks.overlapping(check_in, check_out).none? &&
      external_events.overlapping(check_in, check_out).none?
  end

  # Creates a booking under a row lock so the availability re-check and the insert
  # happen atomically — no two guests can win the same dates in a race.
  def book!(attributes)
    with_lock do
      bookings.create!(attributes)
    end
  end

  def quote(check_in, check_out)
    Quote.new(self, check_in, check_out)
  end

  # The set of nights taken off the market between two dates — used to paint the
  # availability calendar. Half-open, so a check-out day is not counted occupied.
  def occupied_dates(from = Date.current, to = Date.current + 4.months)
    spans  = bookings.occupying.pluck(:check_in, :check_out)
    spans += blocks.pluck(:starts_on, :ends_on)
    spans += external_events.pluck(:starts_on, :ends_on)

    spans.each_with_object(Set.new) do |(starts_on, ends_on), dates|
      (starts_on...ends_on).each { |date| dates << date if date >= from && date < to }
    end
  end

  # Per-date minimum stay for the availability window, listing only the days a
  # season raises above the property's floor — the base covers everything else.
  # Keyed by ISO date so the calendar picker can enforce it as you select.
  def min_nights_overrides(from = Date.current, to = Date.current + 4.months)
    seasonal_rates.where("ends_on >= ? AND starts_on < ?", from, to).each_with_object({}) do |rate, map|
      next unless rate.min_nights.to_i > min_nights

      span = ([ rate.starts_on, from ].max)..([ rate.ends_on, to - 1 ].min)
      span.each { |date| map[date.iso8601] = [ map[date.iso8601].to_i, rate.min_nights ].max }
    end
  end

  # The public catalog only promotes stays with one unambiguous destination.
  # Keep incomplete and inactive units editable in the host panel.
  def self.for_guests
    active.with_attached_photos.with_attached_airbnb_cover.includes(:calendar_sources).select(&:airbnb_url)
  end

  def catalog_image(size = :card)
    cover_photo&.image&.variant(size) || current_airbnb_cover
  end

  # Some older properties were saved with the host's editor URL. Only the
  # listing number is usable by guests. Never forward query strings or tokens.
  def airbnb_listing_ids
    [ airbnb_public_url, airbnb_listing_url ].filter_map { |url| listing_number(url) }.uniq
  end

  def airbnb_url(trip = nil)
    listing = cover_listing_id
    return unless listing

    url = "https://www.airbnb.com.py/rooms/#{listing}"
    query = trip&.airbnb_params(capacity)
    query.present? ? "#{url}?#{URI.encode_www_form(query)}" : url
  end

  def cover_listing_ids
    feeds = calendar_sources.select(&:active?).filter_map(&:numeric_airbnb_id)
    (airbnb_listing_ids + feeds).uniq
  end

  def cover_listing_id
    ids = cover_listing_ids
    ids.first if ids.one?
  end

  def airbnb_source
    listing = cover_listing_id
    return unless listing
    sources = calendar_sources.select { |source| source.active? && source.airbnb_id == listing }
    sources.first if sources.one?
  end

  def current_airbnb_cover
    return unless airbnb_cover.attached?
    listing = cover_listing_id
    airbnb_cover if listing && airbnb_cover.blob.metadata["listing_id"] == listing
  end

  def sync_airbnb_cover_later
    SyncAirbnbCoverJob.perform_later(id) if active? && !selected_welcome_photo && cover_listing_id
  end

  def selected_welcome_photo
    photos.detect { |photo| photo.id == welcome_photo_id && photo.image.attached? } if welcome_photo_id
  end

  def welcome_photo
    selected_welcome_photo || cover_photo
  end

  def welcome_image
    selected_welcome_photo&.image || current_airbnb_cover || cover_photo&.image
  end

  def cover_photo
    photos.detect { |photo| photo.image.attached? }
  end

  # Cached review aggregates, kept fresh by Review's after_commit callbacks. The
  # cache lives on the row so listing grids don't fan out a query per card.
  # Guest reviews only count once the admin approves them.
  def recalculate_reviews!
    scope = reviews.approved.reset
    update_columns(reviews_count: scope.count, rating_cache: scope.average(:rating))
  end

  def rated?
    reviews_count.positive?
  end

  def rating
    rating_cache
  end

  # A property earns Airbnb's "guest favourite" badge once it has a solid body of
  # reviews and a near-perfect average.
  def guest_favorite?
    rated? && rating_cache.to_f >= 4.9 && reviews_count >= 5
  end

  # Site-wide aggregates for the single-operator host card.
  def self.aggregate_rating
    where("reviews_count > 0").average(:rating_cache)
  end

  def self.total_reviews
    sum(:reviews_count)
  end

  def coordinates?
    latitude.present? && longitude.present?
  end

  # Great-circle distance in kilometres between this property and a point, via the
  # haversine formula. Straight-line, not a street route — enough to say "~1.2 km
  # from the Costanera" without needing a routing service.
  def distance_km_to(lat, lng)
    return nil unless coordinates? && lat.present? && lng.present?

    lat1 = latitude.to_f
    lng1 = longitude.to_f
    lat2 = lat.to_f
    lng2 = lng.to_f

    rad = Math::PI / 180
    dlat = (lat2 - lat1) * rad
    dlng = (lng2 - lng1) * rad
    a = (Math.sin(dlat / 2)**2) +
        (Math.cos(lat1 * rad) * Math.cos(lat2 * rad) * (Math.sin(dlng / 2)**2))
    6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a))
  end

  # The nightly rate in effect on a given date: the covering seasonal rate, or the
  # base price when no season applies.
  def rate_for(date)
    seasonal_rates.covering(date).order(:starts_on).pick(:price_per_night_cents) || base_price_cents
  end

  # The minimum stay in effect on a given date: the covering season may raise it
  # above the property's floor.
  def min_nights_on(date)
    [ seasonal_rates.covering(date).order(:starts_on).pick(:min_nights), min_nights ].compact.max
  end

  def to_param
    slug
  end

  private
    def listing_number(url)
      url.to_s.strip[%r{#{CalendarSource::AIRBNB_ORIGIN}(?:rooms|hosting/listings/editor|multicalendar)/(\d{1,24})(?:[/?#]|\z)}, 1]
    end

    def normalize_public_listing
      return if airbnb_public_url.blank?

      if (listing = listing_number(airbnb_public_url))
        self.airbnb_public_url = "https://www.airbnb.com.py/rooms/#{listing}"
      else
        errors.add(:base, "Usá el enlace de Airbnb con /rooms/ y el número del anuncio.")
      end
    end

    def airbnb_cover_settings_changed?
      saved_change_to_airbnb_public_url? || saved_change_to_airbnb_listing_url? ||
        saved_change_to_welcome_photo_id? || saved_change_to_active?
    end

    def set_slug
      self.slug = name.parameterize if slug.blank? && name.present?
    end
end
