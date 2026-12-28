class Welcome < Data.define(:first_name, :departure, :locale, :source, :identity)
  FIRST_NAME = /\A\p{L}[\p{L}\p{M}'’.-]*\z/

  def self.for(property, now: Time.current)
    neutral = new(nil, nil, property.welcome_locale, :neutral, nil)
    date = now.in_time_zone.to_date
    return neutral unless property.active?
    return neutral if property.blocks.overlapping(date, date + 1).exists?

    stays = property.bookings.confirmed.where(check_in: ..date, check_out: date..).filter_map do |booking|
      build(property, now, booking.check_in, booking.check_out, booking, booking.source.to_sym)
    end

    events = property.external_events.merge(CalendarSource.active).where(starts_on: ..date, ends_on: date..)
    events.preload(:calendar_source).each do |event|
      next if event.blocked?
      stay = build(property, now, event.starts_on, event.ends_on, event.airbnb_reservation, :airbnb)
      stays << stay if stay
    end

    stays.one? && stays.first.first_name ? stays.first : neutral
  end

  class << self
    private
      def build(property, now, from, to, reservation, source)
        airbnb = source == :airbnb
        arrival = local_time(from, (airbnb && reservation&.arrival_time) || property.arrival_time)
        departure = local_time(to, (airbnb && reservation&.departure_time) || property.departure_time)
        return unless now >= arrival - property.welcome_lead_minutes.minutes && now < departure

        name = airbnb ? reservation&.first_name : reservation.guest_name
        first = name.to_s.split(/[[:space:]]+/).find(&:present?)
        first = nil unless first&.match?(FIRST_NAME)
        locale = airbnb ? property.welcome_locale : reservation.locale
        new(first&.first(32), departure, locale, source, [ source, reservation&.id, from, to ].join("/"))
      end

      def local_time(date, clock)
        hour, minute = clock.split(":").map(&:to_i)
        Time.zone.local(date.year, date.month, date.day, hour, minute)
      end
  end
end
