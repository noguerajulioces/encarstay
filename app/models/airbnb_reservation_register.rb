# One row per confirmation, even when Airbnb splits payments across transfers.
class AirbnbReservationRegister
  STATES = { paid: "Liquidada", expected: "Prevista", partial: "Parcial", modified: "Modificada",
    cancelled: "Cancelada", unknown: "Sin verificar" }.freeze

  Stay = Data.define(:code, :guest, :listing, :arrival, :departure, :state, :lines, :expected, :changed_on) do
    def net
      lines.sum { |line| line["amount"] } if lines.any?
    end

    def nights
      (departure - arrival).to_i if arrival && departure && departure > arrival
    end

    def upcoming?
      state != :cancelled && departure && departure > Date.current
    end

    def host_url
      return if Rails.env.development? && ENV["INCOME_DEMO"] && ENV["RESERVATION_LINKS"] != "real"
      AirbnbReservation.host_url(code)
    end
  end

  attr_reader :stays, :homes

  def initialize
    ledger = AirbnbLedger.latest
    @feed = AirbnbIncomeFeed.new(ledger || AirbnbLedger.new(ends_on: Date.new(1970), payments: []))
    @homes = Property.includes(:calendar_sources).group_by { |home| listing_for(home) }
      .filter_map { |name, group| [ name, group.first ] if name && group.one? }.to_h
    historical = ledger ? ledger.lines.reject { |line| line["kind"] == AirbnbLedger::COHOST } : []
    movements = (historical + @feed.payments).group_by { |line| line["code"] }
    reservations = AirbnbReservation.all.index_by(&:code)
    @guests = AirbnbGuestName.pluck(:code, :name).to_h
    @expected = @feed.forecasts.index_by { |row| row["code"] }
    @changes = @feed.pending.index_by { |row| row["code"] }
    codes = movements.keys | @feed.confirmed.keys | reservations.keys
    @stays = codes.compact.filter_map do |code|
      build(code, reservations[code], movements.fetch(code, []))
    end
  end

  def listing_for(home)
    id = home.cover_listing_id
    @feed.listing_name(id) if id
  end

  def upcoming(rows)
    rows.select(&:upcoming?).sort_by { |stay| [ stay.arrival || stay.departure, stay.code ] }
  end

  private
    def build(code, reservation, lines)
      confirmation = @feed.confirmed.fetch(code, {})
      listing_id = confirmation["listing_id"] || reservation&.listing_id
      name = lines.first&.dig("listing") || @feed.listing_name(listing_id, code)
      historical = lines.find { |line| line["kind"] == "Reserva" } || lines.first
      arrival = csv_date(historical, "check_in") || confirmation["starts_on"]&.to_date || reservation&.starts_on
      departure = csv_date(historical, "check_out") || confirmation["ends_on"]&.to_date || reservation&.ends_on
      return if !name && !arrival && lines.empty?

      cancelled = reservation&.cancelled_at || @feed.bookings[code]&.last&.kind == "cancelled" ||
        lines.any? { |line| line["kind"] == "Tarifa de cancelación" }
      paid = lines.any? { |line| [ "Reserva", "Alojamiento" ].include?(line["kind"]) }
      expected = @expected.dig(code, "amount")
      changed = @changes.dig(code, "changed_on")
      state = if cancelled
        :cancelled
      elsif changed
        :modified
      elsif expected
        paid ? :partial : :expected
      elsif paid
        :paid
      else
        :unknown
      end
      guest = @guests[code] || (reservation&.first_name.presence unless cancelled)
      guest = nil if listing_id && reservation&.listing_id && listing_id != reservation.listing_id
      Stay.new(code:, guest:, listing: name || "Sin vincular", arrival:, departure:, state:, lines:,
        expected: cancelled ? nil : expected, changed_on: changed)
    end

    def csv_date(line, field)
      Date.strptime(line[field], "%m/%d/%Y") if line && line[field].present?
    rescue Date::Error
      nil
    end
end
