# Replay the stored notifications against the closed CSV period. Rebuilding this
# projection lets late confirmations and corrected notices resolve earlier gaps.
class AirbnbIncomeFeed
  attr_reader :confirmed, :bookings, :payments, :forecasts, :pending, :issues

  def initialize(ledger)
    @cutoff = ledger.ends_on
    @history = ledger.lines
    @covered = @history.reject { |row| row["kind"] == AirbnbLedger::COHOST }.group_by { |row| row["date"] }
    @payments, @forecasts, @pending, @issues = [], [], [], []
    @rent_dates = {}
    events = AirbnbIncomeEvent.order(:received_at, :id).to_a
    @bookings = events.select { |e| e.details["code"].present? }.group_by { |e| e.details["code"] }
    @confirmed = @bookings.transform_values { |group| group.reverse.find { |e| e.kind == "confirmed" }&.details }.compact
    payouts = events.select { |e| e.kind == "payout" }
    index_listings(payouts)
    @paid = Hash.new(0)
    @history.each do |row|
      next unless row["kind"] == "Reserva"
      add_rent(row["code"], row["listing"], row["amount"], row["date"].to_date.end_of_day)
    end
    reconcile(payouts)
    events.each do |event|
      next unless event.received_at.to_date >= @cutoff && %w[ unknown unmatched ].include?(event.kind)
      next if event.details["reference"] && @resolved.include?(event.details["reference"])
      review(event, "Aviso sin desglose verificable")
    end
    @bookings.each { |code, group| forecast(code, group) }
  end

  def listing_name(id, code = nil)
    listing_for("listing_id" => id, "code" => code)
  end

  private
    def index_listings(payouts)
      @names = @history.group_by { |row| row["code"] }.transform_values { |rows| rows.pluck("listing").uniq }
      evidence = @confirmed.values + payouts.flat_map { |e| e.details["lines"] }
      @booking_ids = evidence.group_by { |row| row["code"] }.transform_values { |rows| rows.pluck("listing_id").compact.uniq }
      @aliases = evidence.group_by { |row| row["listing_id"] }.transform_values do |rows|
        rows.flat_map { |row| @names.fetch(row["code"], []) }.uniq
      end
      properties = Property.includes(:calendar_sources).flat_map do |home|
        home.cover_listing_ids.map { |id| [ id, home.name ] }
      end
      @homes = properties.group_by(&:first).transform_values { |pairs| pairs.map(&:last) }
    end

    def listing_for(line)
      id, code = line.values_at("listing_id", "code")
      return if id.blank?
      return if code && @booking_ids.fetch(code, []).many?
      names = @aliases[id].presence || @homes[id]
      names.first if names&.one?
    end

    def fingerprint(details)
      details["lines"].map { |line| line.values_at("code", "listing_id", "type", "amount").to_json }.sort
    end

    def reconcile(payouts)
      @resolved = Set.new
      seen = {}
      conflicts = payouts.group_by { |e| e.details["reference"] }.select do |ref, notices|
        ref.present? && notices.map { |e| [ e.details["sent_on"], fingerprint(e.details) ] }.uniq.many?
      end
      # Prefer a dated notice with a payment reference over an unreferenced copy.
      payouts.sort_by { |e| e.details["reference"].present? ? 0 : 1 }.each do |event|
        data = event.details
        reference = data["reference"].presence
        date = data["sent_on"]&.to_date
        if date.nil?
          review(event, "Falta la fecha de pago") if event.received_at.to_date >= @cutoff
          next
        end
        signature = [ date, fingerprint(data) ]
        key = reference || signature
        if conflicts.key?(reference)
          review(event, "Referencia con datos diferentes") if conflicts[reference].first == event
          next
        end
        next if reference && seen.key?(key)
        if !reference && seen.value?(signature)
          review(event, "Posible pago repetido sin referencia") if date > @cutoff
          next
        end
        lines = data["lines"]
        unless lines.any? && lines.sum { |l| l["amount"] } == data["total"]
          review(event, "El detalle no coincide con la transferencia")
          next
        end
        seen[key] = signature
        @resolved << reference if reference
        if date <= @cutoff
          check_overlap(event, date, lines) if date == @cutoff || event.received_at.to_date > @cutoff
          next
        end
        lines.each { |line| record(event, date, line) unless line["type"] == "cohost" }
      end
    end

    def check_overlap(event, date, lines)
      covered = @covered.fetch(date.iso8601, [])
      lines.each do |line|
        next if line["type"] == "cohost"
        match = covered.index do |r|
          r["code"] == line["code"] && r["amount"] == line["amount"] && r["listing"] == listing_for(line) &&
            r["kind"] != AirbnbLedger::COHOST && (r["kind"] == "Reserva") == (line["type"] == "rent")
        end
        match ? covered.delete_at(match) : review(event, "Verificar cruce con el historial", line["code"])
      end
    end

    def record(event, date, line)
      code, type, amount = line.values_at("code", "type", "amount")
      name = listing_for(line)
      return review(event, "Anuncio sin identificar", code) unless name
      return review(event, "Concepto sin identificar", code) unless %w[ rent adjustment resolution ].include?(type)
      if type == "rent"
        return review(event, "Pago sin reserva", code) if code.blank?
        add_rent(code, name, amount, [ date.end_of_day, event.received_at ].min)
      end
      @payments << { "date" => date.iso8601, "listing" => name, "code" => code, "amount" => amount,
        "kind" => type == "rent" ? "Alojamiento" : "Ajuste de Airbnb" }
    end

    def add_rent(code, name, amount, paid_at)
      @paid[code] += amount
      key = [ code, name ]
      @rent_dates[key] = paid_at if amount.positive? && (!@rent_dates[key] || paid_at > @rent_dates[key])
    end

    def forecast(code, group)
      event = group.last
      terms = @confirmed[code]
      return if event.kind == "cancelled"
      return if !terms && event.received_at.to_date < @cutoff
      start = terms&.dig("starts_on")&.to_date
      finish = terms&.dig("ends_on")&.to_date
      return if (finish || start)&.before?(@cutoff) && event.received_at.to_date < @cutoff
      terms = terms&.merge(event.details) if event.kind == "updated"
      name = listing_for(terms || event.details)
      return review(event, "Anuncio sin identificar", code) unless name
      start = terms&.dig("starts_on")&.to_date
      if event.kind == "updated" && !event.details["net"].is_a?(Integer)
        # Only a verified accommodation payment after this change resolves it.
        paid_at = @rent_dates[[ code, name ]]
        return if paid_at && paid_at >= event.received_at
        @pending << { "date" => (start || event.received_at.to_date).iso8601, "listing" => name,
          "code" => code, "starts_on" => start, "changed_on" => event.received_at.to_date }
        return
      end
      return review(event, "Reserva sin importe o fecha", code) unless start && terms["net"].is_a?(Integer)
      balance = terms["net"] - @paid[code]
      return if balance.zero?
      return review(event, "Pago superior a la previsión", code) if balance.negative?
      @forecasts << { "overdue" => start + 1.day < Date.current, "date" => start.iso8601, "listing" => name, "amount" => balance, "code" => code }
    end

    def review(event, reason, code = nil)
      @issues << { date: event.received_at.to_date, reason:, code: code || event.details["reference"] }
    end
end
