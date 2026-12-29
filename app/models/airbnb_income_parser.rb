# Parse only financial fields from authenticated notices. All amounts are USD cents.
class AirbnbIncomeParser
  PRICE = /-?\$(?:\d{1,3}(?:,\d{3})+|\d{1,10})\.\d{2}(?!\d)/
  LINE = /(#{PRICE}) USD ([^•$]{1,65}) • (\d{1,2}\/\d{1,2}\/\d{4}) - (\d{1,2}\/\d{1,2}\/\d{4}) [^$]{1,220}?\((\d{1,24})\) (#{AirbnbNotice::CODE})\b/i

  attr_reader :guest_name

  def initialize(message)
    @message = message
    @text = message.body.to_s.gsub(/[[:space:]]+/, " ").strip
  end

  def parse
    subject = @message.subject.squish
    return legacy_payout if subject.match?(/\A(?:Enviamos un pago de |A .+ payout was sent)/i)
    return payout if subject.match?(/\ATe enviamos un cobro/i)
    return [ "ignored", {} ] if @text.match?(/\A(?:%opentrack% )?Se confirmó tu reservación ¡Todo listo para viajar/i)

    return [ "ignored", {} ] if subject.match?(/\AReservación confirmada para /i) && !@text.match?(/PAGO AL ANFITRIÓN/i)

    # Older Spanish subjects had two periods after the month or direction marks.
    subject = subject.delete("\u2066\u2067\u2068\u2069").sub(/\.\.\z/, ".")
    notice = AirbnbNotice.parse(**@message.to_h.merge(subject:))
    return [ "unknown", {} ] unless notice
    if notice.kind == :updated
      change = terms
      return [ "updated", { code: notice.code }.merge(change) ]
    end
    return [ notice.kind.to_s, { code: notice.code } ] unless notice.kind == :confirmed

    @guest_name = AirbnbNotice.guest_name(subject, notice.first_name)
    stay = notice.to_h.slice(:code, :listing_id, :starts_on, :ends_on)
    [ "confirmed", stay.merge(terms) ]
  rescue Date::Error, ArgumentError, RangeError
    [ "unknown", {} ]
  end

  private
    def cents(value)
      value&.delete("$,.")&.to_i
    end

    def terms
      # Guest messages precede the schedule and can contain arbitrary text.
      schedule = @text.partition(/Llegada Salida /i).last
      guest, _, host = schedule.partition(/PAGO AL ANFITRIÓN/i)
      return {} unless guest.match?(/TOTAL \(USD\)/i) && host.present?
      host = host.split(/Ver ingresos|Espera el tiempo|Te enviaremos/i, 2).first
      cleaning = /Tarifa de limpieza(?: para estancias cortas)? (#{PRICE})/i
      fees = (guest.scan(cleaning) + host.scan(cleaning)).flatten.uniq
      earned = cents(host[/GANAS (#{PRICE})/i, 1])
      cohost = cents(host[/(?:Comisión|Cobro) del coanfitrión (#{PRICE})/i, 1])
      return {} unless earned && fees.size <= 1
      return {} if host.match?(/coanfitrión/i) && !cohost
      return {} if cohost&.positive?

      { currency: "USD", guest: cents(guest[/TOTAL \(USD\) (#{PRICE})/i, 1]),
        rent: cents(host[/(?:Precio total de la estancia|Tarifa de la habitación por \d+ noches?) (#{PRICE})/i, 1]),
        cleaning: cents(fees.first), pets: cents(host[/Tarifa por mascotas (#{PRICE})/i, 1]),
        discounts: host.scan(/(?:Ajuste del precio por noche|Descuento [^$]{1,85}?) (#{PRICE})/i).sum { |v| cents(v.first) },
        commission: cents(host[/Tarifa de servicio para anfitriones(?: \([^)]+\))? (#{PRICE})/i, 1]),
        host: earned, cohost: -cohost.to_i, net: earned - cohost.to_i }
    end

    def legacy_payout
      section = @text.split(/(?:Detalles Monto|Details Amount)/i, 2).last
      section, _, ending = section.partition(/(?:Monto pagado|Amount paid) \(USD\)/i)
      total = cents(ending[/\A (#{PRICE})/, 1])
      entries = section.scan(%r{(Home|Reservation|Cancellation Fee) (\d{2}/\d{2}/\d{4}) - (\d{2}/\d{2}/\d{4}) (#{AirbnbNotice::CODE}) [^$]{1,350}?(?:ID del anuncio|Listing ID): ?(\d{1,24}) (#{PRICE})}i)
      lines = entries.map do |label, start, finish, code, listing, amount|
        { code: code.upcase, listing_id: listing, starts_on: Date.strptime(start, "%m/%d/%Y"),
          ends_on: Date.strptime(finish, "%m/%d/%Y"), type: label == "Cancellation Fee" ? "adjustment" : "rent", amount: cents(amount) }
      end
      # Resolution payouts can lack a reservation code. Keep them in the bank
      # transfer, but never attribute them to another stay in the same batch.
      section.scan(%r{Resolution Payout \d{2}/\d{2}/\d{4} - \d{2}/\d{2}/\d{4} Resolution Payout (?:ID del anuncio|Listing ID): ?(\d{1,24}) (#{PRICE})}i) do |listing, amount|
        lines << { listing_id: listing, type: "resolution", amount: cents(amount) }
      end
      return [ "unmatched", { total: } ] unless total && lines.any? && lines.size == section.scan(PRICE).size &&
        lines.sum { |line| line[:amount] } == total

      [ "payout", { total:, lines:, expected_on: date_for(/antes del (\d+) de (\p{L}+) de (\d{4})/i) } ]
    end

    # Airbnb used both month-first and day-first numeric dates. Preserve both
    # possible intervals and require the confirmation to resolve ambiguity.
    def intervals(start, finish)
      [ "%d/%m/%Y", "%m/%d/%Y" ].filter_map do |format|
        a, b = [ start, finish ].map { |date| Date.strptime(date, format) }
        [ a, b ] if b > a
      rescue Date::Error
        nil
      end.uniq
    end

    def payout
      total = cents(@text[/Total pagado: (#{PRICE}) USD/i, 1])
      section = @text.partition(/\bDetalles\b/i).last.partition(/Total pagado:/i).first
      lines = section.scan(LINE).map do |price, label, start, finish, listing, code|
        type = case label.downcase
        when "alojamiento" then "rent"
        when "comisión del coanfitrión", "cobro del coanfitrión" then "cohost"
        when /\A(?:ajuste|resolución|cobro de la resolución|tarifa de cancelación|reembolso|pago de resolución)\b/ then "adjustment"
        else "unknown"
        end
        dates = intervals(start, finish)
        return [ "unmatched", { total: } ] if dates.empty?
        { code: code.upcase, listing_id: listing, starts_on: dates.first.first, ends_on: dates.first.last,
          intervals: dates, type:, amount: cents(price) }
      end
      data = { reference: @text[/ID de cobro ([A-Z0-9-]{5,60})\b/, 1], total:,
        sent_on: date_for(/se envió el (\d+) de (\p{L}+)(?: de (\d{4}))?/i),
        expected_on: date_for(/a más tardar el (\d+) de (\p{L}+)(?: de (\d{4}))?/i) }
      return [ "unmatched", data ] unless total && lines.any? && lines.size == section.scan(/ USD /).size &&
        lines.sum { |l| l[:amount] } == total

      [ "payout", data.merge(lines:) ]
    end

    def date_for(pattern)
      day, month, year = @text.match(pattern)&.captures
      number = AirbnbNotice::MONTHS.index(month.to_s.downcase)&.next
      return unless number
      received = @message.received_at.to_date
      return Date.new(year.to_i, number, day.to_i) if year
      (received.year - 1..received.year + 1).filter_map do |y|
        Date.new(y, number, day.to_i) if Date.valid_date?(y, number, day.to_i)
      end.min_by { |d| (received - d).abs }
    end
end
