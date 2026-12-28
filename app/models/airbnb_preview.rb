require "net/http"
require "tempfile"

# One local dry run. Never a source of availability or a live TV name.
class AirbnbPreview < Data.define(:first_name, :title, :listing_id, :arrival, :departure, :expires_at, :code_digest, :result, :checked_at)
  class Invalid < StandardError; end

  def check_calendar(url, http: Net::HTTP)
    verdict = compare_calendar(url, http:)
    if self.class.current&.code_digest == code_digest
      self.class.save(with(result: verdict.to_s, checked_at: Time.current.strftime("%H:%M")))
    end
    verdict
  end

  private def compare_calendar(url, http:)
    return :invalid unless url.is_a?(String) && url.bytesize <= 1024
    match = CalendarSource::AIRBNB_FEED.match(url.strip)
    return :invalid unless match
    return :another_listing if match[:listing] && match[:listing] != listing_id

    uri = URI.parse(match[0])
    response = http.start(uri.host, 443, use_ssl: true, open_timeout: 5, read_timeout: 12) do |client|
      client.get(uri.request_uri)
    end
    return :unavailable unless response.code == "200" && response.body.bytesize <= 2.megabytes
    events = CalendarSource.read_events(response.body).select do |event|
      event.dtstart.to_date < departure.to_date && event.dtend.to_date > arrival.to_date
    end
    return :mismatch unless events.one?
    entry = events.first
    return :mismatch unless entry.dtstart.to_date == arrival.to_date && entry.dtend.to_date == departure.to_date
    event = ExternalEvent.new(summary: entry.summary.to_s, raw_payload: entry.to_ical)
    return :mismatch unless event.confirmable?
    return :matched if event.airbnb_code && Digest::SHA256.hexdigest(event.airbnb_code) == code_digest
    return :dates_only if !event.reservation_link? && event.summary.strip.casecmp?("Reserved")
    :mismatch
  rescue StandardError
    # Never echo a URL, response body or exception containing the private query.
    :unavailable
  end

  def self.prepare!(data)
    raise Invalid unless Rails.env.development? || Rails.env.test?
    message = AirbnbMailbox.new(nil).read_message(data)
    notice = message && AirbnbNotice.parse(**message.to_h)
    raise Invalid unless notice&.kind == :confirmed && Welcome::FIRST_NAME.match?(notice.first_name)

    arrival = notice.starts_on.in_time_zone.change(**clock(notice.arrival_time))
    departure = notice.ends_on.in_time_zone.change(**clock(notice.departure_time))
    raise Invalid if departure <= Time.current

    preview = new(notice.first_name.first(32), title_from(message.body, notice.listing_id), notice.listing_id,
      arrival, departure, [ 6.hours.from_now, departure ].min, Digest::SHA256.hexdigest(notice.code), nil, nil)
    save(preview)
  end

  def self.save(preview)
    raise Invalid unless Rails.env.development? || Rails.env.test?
    payload = encryptor.encrypt_and_sign(preview.to_h, expires_at: preview.expires_at)
    Tempfile.create("airbnb", path.dirname) do |file|
      file.write(payload)
      file.close
      File.rename(file.path, path)
    end
    preview
  end

  def self.current
    return unless Rails.env.development? || Rails.env.test?
    fields = encryptor.decrypt_and_verify(File.binread(path))
    return clear unless fields
    %w[ arrival departure expires_at ].each { |key| fields[key] = Time.zone.iso8601(fields.fetch(key)) }
    new(**fields.symbolize_keys.reverse_merge(result: nil, checked_at: nil))
  rescue Errno::ENOENT, ActiveSupport::MessageEncryptor::InvalidMessage
    nil
  end

  def self.clear
    path.delete if path.exist?
    nil
  end

  class << self
    private
      def path
        Rails.root.join("tmp", "airbnb-preview-#{Rails.env}.enc")
      end

      def encryptor
        key = Rails.application.key_generator.generate_key("airbnb-local-preview-v1", 32)
        ActiveSupport::MessageEncryptor.new(key, cipher: "aes-256-gcm", serializer: :json)
      end

      def clock(value)
        hour, min = value.split(":").map(&:to_i)
        { hour:, min: }
      end

      def title_from(body, listing_id)
        lines = body.lines.map(&:strip).compact_blank
        index = lines.index { |line| line.match?(AirbnbNotice::LISTING) }
        title = index && lines[index + 1]
        return "Anuncio #{listing_id}" unless title&.match?(/\A[\p{L}][\p{L}\p{M}0-9 .,¿?¡!&'’()-]{2,92}\z/)
        title == title.upcase ? title.capitalize : title
      end
  end
end
