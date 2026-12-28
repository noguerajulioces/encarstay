class Welcome < Data.define(:first_name, :departure, :locale, :source, :identity)
  FIRST_NAME = /\A\p{L}[\p{L}\p{M}'’.-]*\z/

  def self.for(property, now: Time.current)
    neutral = new(nil, nil, property.welcome_locale, :neutral, nil)
    date = now.in_time_zone.to_date
    return neutral unless property.active?
    return neutral if property.blocks.overlapping(date, date + 1).exists?

    source = property.airbnb_source
    return neutral unless source&.current_for_display?

    stays = source.external_events.where(starts_on: ..date, ends_on: date..).filter_map do |event|
      next if event.blocked?
      build(property, now, event)
    end
    stays.one? && stays.first.first_name ? stays.first : neutral
  end

  class << self
    private
      def build(property, now, event)
        reservation = event.airbnb_reservation if event.airbnb_stay?
        arrival = local_time(event.starts_on, reservation&.arrival_time || property.arrival_time)
        departure = local_time(event.ends_on, reservation&.departure_time || property.departure_time)
        return unless now >= arrival - property.welcome_lead_minutes.minutes && now < departure

        # Count an unidentified stay too, so an overlap can never expose a name.
        first = reservation&.first_name.to_s.split(/[[:space:]]+/).find(&:present?)
        first = nil unless first&.match?(FIRST_NAME)
        identity = [ :airbnb, reservation&.id, event.starts_on, event.ends_on ].join("/")
        new(first&.first(32), departure, property.welcome_locale, :airbnb, identity)
      end

      def local_time(date, clock)
        hour, minute = clock.split(":").map(&:to_i)
        Time.zone.local(date.year, date.month, date.day, hour, minute)
      end
  end
end
