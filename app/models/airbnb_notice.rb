require "date"

class AirbnbNotice < Data.define(:kind, :code, :listing_id, :first_name, :starts_on, :ends_on, :arrival_time, :departure_time)
  MONTHS = %w[ enero febrero marzo abril mayo junio julio agosto septiembre octubre noviembre diciembre ]
  CODE = /[a-z0-9]{8,12}/i
  HOST = %r{(?<![^\s\[<(])https://(?:www\.)?airbnb\.com(?:\.py)?/}i
  RESERVATION = %r{#{HOST}hosting/reservations/details/(#{CODE})(?=[/?#\s\]]|\z)}i
  LISTING = %r{#{HOST}rooms/(\d{1,24})(?=[/?#\s\]]|\z)}i
  CONFIRMED = /\AReservación confirmada [-–—] (\p{L}[\p{L}\p{M}'’.-]{0,39})(?: .+)? llega el (\d{1,2}) (?:de )?(\p{L}+)\.?\z/i
  DAY = /(?:\p{L}+\.?,? )?(\d{1,2}) de (\p{L}+)\.?(?: de (\d{4}))?/
  CLOCK = /(\d{1,2}):([0-5]\d)(?: ?([ap])\.? ?m\.?)?/i
  SCHEDULE = /\A#{DAY} #{DAY} #{CLOCK} #{CLOCK} (?:Huéspedes|Viajeros)\b/i

  def self.parse(subject:, body:, received_at:)
    subject = subject.to_s.gsub(/[[:space:]]+/, " ").strip
    body = body.to_s.gsub(/[[:space:]]+/, " ")

    case subject
    when /\ACancelada: reservación (#{CODE})(?: del? .+)?\z/i
      new(:cancelled, $1.upcase, nil, nil, nil, nil, nil, nil)
    when /\AReservación actualizada\z/i
      code = unique_value(body, RESERVATION)
      new(:updated, code.upcase, nil, nil, nil, nil, nil, nil) if code
    when CONFIRMED
      confirmation(Regexp.last_match, body, received_at.to_date)
    end
  end

  def self.guest_name(subject, fallback)
    subject = subject.to_s.squish.delete("\u2066\u2067\u2068\u2069").sub(/\.\.\z/, ".")
    name = subject[/\AReservación confirmada [-–—] (.+) llega el \d{1,2} (?:de )?\p{L}+\.?\z/i, 1]
    return fallback unless name&.match?(/\A[\p{L}\p{M} .’'&-]{1,120}\z/) && name.split.first == fallback
    name
  end

  class << self
    private
      def confirmation(header, body, received)
        details, schedule, extra = body.split(/Llegada Salida /i, 3)
        return if extra || !schedule

        listing = unique_value(details, LISTING)
        codes = body.scan(RESERVATION) + schedule.scan(/Código de confirmación (#{CODE})\b/i)
        codes = codes.flatten.map(&:upcase).uniq
        return unless listing && codes.one?

        fields = SCHEDULE.match(schedule)&.captures
        return unless fields
        arrival = local_date(*fields[0, 3], received)
        departure = local_date(*fields[3, 3], arrival)
        return if fields[2].nil? && departure <= received
        return unless departure > arrival && arrival.day == header[2].to_i && arrival.month == month(header[3])

        check_in = local_time(*fields[6, 3])
        check_out = local_time(*fields[9, 3])
        return unless check_in && check_out
        new(:confirmed, codes.first, listing, header[1], arrival, departure, check_in, check_out)
      rescue Date::Error
        nil
      end

      def unique_value(text, pattern)
        values = text.scan(pattern).flatten.uniq
        values.first if values.one?
      end

      def local_date(day, name, year, reference)
        number = month(name)
        if year.nil?
          year = reference.year
          year += 1 if number < reference.month
        end
        Date.new(year.to_i, number, day.to_i)
      end

      def month(name)
        value = name.downcase
        value = "sep" if %w[ set sept setiembre ].include?(value)
        MONTHS.index { |m| m == value || m[0, 3] == value }&.next || raise(Date::Error)
      end

      def local_time(hour, minutes, period)
        return format("%02d:%s", hour.to_i, minutes) if !period && hour.to_i < 24
        return unless period && hour.to_i.between?(1, 12)
        format("%02d:%s", hour.to_i % 12 + (period.downcase == "p" ? 12 : 0), minutes)
      end
  end
end
