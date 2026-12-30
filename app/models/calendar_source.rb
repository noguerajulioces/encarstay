require "net/http"

class CalendarSource < ApplicationRecord
  DISPLAY_WINDOW = 75.minutes
  AIRBNB_ORIGIN = %r{\Ahttps://(?:www\.)?airbnb\.com(?:\.py)?/}i
  AIRBNB_FEED = %r{#{AIRBNB_ORIGIN}calendar/ical/(?:(?<listing>\d{1,24})|t/(?<token>[a-zA-Z0-9_-]{16,128}))\.ics(?:\?[a-zA-Z0-9_.%=&~-]+)?\z}

  belongs_to :property
  has_many :external_events, dependent: :destroy

  scope :active, -> { where(active: true) }
  scope :stale, -> { active.where("last_synced_at IS NULL OR last_synced_at < ?", 2.hours.ago) }

  validates :name, presence: true
  validates :ical_url, presence: true
  validate :one_airbnb_calendar, on: :airbnb_setup, if: :active?
  before_update :reset_sync, if: -> { ical_url_changed? || active_changed? }
  after_commit :update_cover_source, if: :airbnb_source_changed?

  def airbnb_id
    feed = AIRBNB_FEED.match(ical_url.to_s)
    return unless feed
    ids = (property.airbnb_listing_ids + [ feed[:listing] ]).compact.uniq
    ids.first if ids.one?
  end

  def numeric_airbnb_id
    AIRBNB_FEED.match(ical_url.to_s)&.[](:listing)
  end

  def tokenized_airbnb?
    AIRBNB_FEED.match(ical_url.to_s)&.[](:token).present?
  end

  def current_for_display?
    active? && last_status == "ok" && last_synced_at && last_synced_at >= DISPLAY_WINDOW.ago
  end

  def awaiting_first_sync?
    last_synced_at.nil? && last_status.blank? && updated_at >= DISPLAY_WINDOW.ago
  end

  # Downloads the .ics and imports it, recording sync status. Any error is captured
  # in last_status (and re-raised so the job can retry).
  def import!
    revision = updated_at
    started = Time.current
    contents = fetch_ical
    with_lock do
      return unless active? && updated_at == revision
      import_from(contents)
      update!(last_synced_at: started, last_status: "ok")
    end
  rescue => error
    self.class.where(id: id, updated_at: revision).update_all(last_status: "error: #{error.class}", updated_at: Time.current)
    raise
  end

  # Upserts events by UID, drops the ones that vanished from the feed (= cancelled
  # upstream), and raises a collision alert for any new/changed event that overlaps
  # a direct booking. Separated from the HTTP fetch so it can be tested directly.
  def import_from(ical_string)
    events = self.class.read_events(ical_string)
    changed = transaction { sync_events(events) }
    alert_collisions(changed)
  end

  def self.read_events(text)
    calendars = Icalendar::Calendar.parse(text)
    events = calendars.flat_map(&:events)
    if calendars.empty? || calendars.size != text.scan(/^BEGIN:VCALENDAR\r?$/i).size ||
        calendars.size != text.scan(/^END:VCALENDAR\r?$/i).size ||
        events.size != text.scan(/^BEGIN:VEVENT\r?$/i).size ||
        events.size != text.scan(/^END:VEVENT\r?$/i).size ||
        events.size != text.scan(/^UID(?:;[^:\r\n]*)?:/i).size
      raise ArgumentError, "Calendario incompleto"
    end
    if events.any? { |e| e.uid.blank? || !e.dtstart || !e.dtend || e.dtend.to_date <= e.dtstart.to_date } ||
        events.map { |e| e.uid.to_s }.uniq.size != events.size
      raise ArgumentError, "Evento incompleto o duplicado"
    end
    events.reject { |event| event.status.to_s.casecmp?("CANCELLED") }
  end

  private
    def one_airbnb_calendar
      unless AIRBNB_FEED.match?(ical_url.to_s)
        return errors.add(:base, "Pegá el enlace privado de exportación iCal de Airbnb que termina en .ics.")
      end
      unless airbnb_id
        return errors.add(:base, "Revisá que el enlace público y el calendario correspondan al mismo anuncio de Airbnb.")
      end

      other = CalendarSource.active.where.not(id: id).includes(:property).find do |source|
        next unless AIRBNB_FEED.match?(source.ical_url.to_s)
        source.property_id == property_id || source.ical_url == ical_url || source.airbnb_id == airbnb_id
      end
      errors.add(:base, "Ya hay un calendario conectado para este alojamiento o anuncio. Revisá las conexiones.") if other
    end

    def airbnb_source_changed?
      return false if destroyed_by_association
      return false unless destroyed? || saved_change_to_ical_url? || saved_change_to_active?
      numeric_airbnb_id || AIRBNB_FEED.match(ical_url_before_last_save.to_s)&.[](:listing)
    end

    def update_cover_source
      home = Property.find_by(id: property_id)
      return unless home
      home.touch if home.airbnb_cover.attached?
      home.sync_airbnb_cover_later
    end

    def reset_sync
      self.last_status = self.last_synced_at = nil
    end

    def fetch_ical
      uri = URI.parse(ical_url)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 10, read_timeout: 15) do |http|
        http.get(uri.request_uri)
      end
      response.value # raises unless 2xx
      response.body
    end

    def sync_events(events)
      seen_uids = []
      changed = []

      events.each do |event|
        uid = event.uid.to_s
        starts_on = event.dtstart.to_date
        ends_on = event.dtend.to_date

        record = external_events.find_or_initialize_by(uid: uid)
        record.assign_attributes(starts_on: starts_on, ends_on: ends_on,
          summary: event.summary.to_s.presence, raw_payload: event.to_ical)
        changed << record if record.new_record? || record.changed?
        record.save!
        seen_uids << uid
      end

      external_events.where.not(uid: seen_uids).destroy_all
      external_events.reset
      changed
    end

    def alert_collisions(events)
      events.each do |event|
        property.bookings.occupying.overlapping(event.starts_on, event.ends_on).find_each do |booking|
          BookingMailer.with(booking: booking, event: event).collision_alert.deliver_later
        end
      end
    end
end
