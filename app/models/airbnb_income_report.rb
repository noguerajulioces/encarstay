class AirbnbIncomeReport
  attr_reader :stays, :issues, :payouts

  class Stay
    attr_reader :data, :property, :lines, :reason, :date, :code, :listing

    def initialize(code, history, properties)
      @code = code
      @lines = history.select { |e| e["type"] }
      @data = history.reverse.find { |e| e["kind"] == "confirmed" } || lines.first || history.last
      @listing = data["listing_id"]
      @property = properties[listing]
      @date = if data["kind"] == "confirmed" || data.fetch("intervals", []).size == 1
        data["starts_on"].to_date
      else
        data["received_at"].to_date
      end
      @reason = check(history)
    end

    def name
      property&.name || (listing ? "Anuncio #{listing}" : "Sin anuncio")
    end

    def nights
      data["ends_on"] && date == data["starts_on"].to_date ? (data["ends_on"].to_date - date).to_i : 0
    end

    def net
      data["net"] if data["kind"] == "confirmed"
    end

    def cleaning
      data["cleaning"]
    end

    def sent
      lines.sum { |l| l["amount"] }
    end

    # Airbnb may add a co-host between booking and settlement. Only accept
    # this change when the transfer exactly accounts for the original net.
    def cleaning_only_payout?
      return false unless net && cleaning && data["host"] == net && sent == cleaning && net > cleaning
      lines.one? { |l| l["type"] == "rent" && l["amount"] == net } &&
        lines.one? { |l| l["type"] == "cohost" && l["amount"] == cleaning - net } && lines.size == 2
    end

    def status
      return reason if reason
      lines.any? ? "Conciliado" : "Sin aviso de cobro"
    end

    def allocatable?
      !reason && property&.income_owner.present?
    end

    def share(person)
      return 0 unless allocatable?
      rent_for(person) + cleaning_for(person)
    end

    def rent_for(person)
      allocatable? && property.income_owner == person ? net - cleaning : 0
    end

    def cleaning_for(person)
      allocatable? && property.cleaning_recipient == person ? cleaning : 0
    end

    private
      def check(history)
        return "Cancelada" if history.any? { |e| e["kind"] == "cancelled" }
        return "Cambio comunicado" if history.any? { |e| e["kind"] == "updated" && e["received_at"] >= data["received_at"] }
        return "Sin confirmación" unless data["kind"] == "confirmed"
        return "Importe sin verificar" unless net && net >= 0
        return "Limpieza sin detallar" unless cleaning && cleaning.between?(0, net)
        return "Anuncio sin vincular" unless property
        return if lines.empty?
        mismatched = lines.any? do |line|
          dates = line["intervals"] || [ line.values_at("starts_on", "ends_on") ]
          line["listing_id"] != listing || !dates.include?(data.values_at("starts_on", "ends_on"))
        end
        return "Cambio de estadía" if mismatched
        return "Ajuste de Airbnb" if lines.any? { |l| l["type"] == "adjustment" }
        rent = lines.select { |l| l["type"] == "rent" }.sum { |l| l["amount"] }
        "Diferencia de cobro" if rent != net || (sent != data["host"] && !cleaning_only_payout?)
      end
  end

  def initialize(properties)
    listings = properties.group_by(&:cover_listing_id).filter_map do |id, homes|
      [ id, homes.first ] if id && homes.one?
    end.to_h
    @issues = []
    @payouts = []
    records = []
    seen = {}
    AirbnbIncomeEvent.order(:received_at, :id).each do |event|
      fields = event.details.merge("kind" => event.kind, "received_at" => event.received_at)
      case event.kind
      when "ignored" then next
      when "unknown", "unmatched" then @issues << event
      when "payout"
        key = fields["reference"] || [ fields["sent_on"] || event.received_at.to_date, fields["lines"] ]
        next if seen[key]
        seen[key] = true
        @payouts << fields
        fields["lines"].each { |line| records << line.merge(fields.except("lines")) if line["code"] }
      else
        records << fields
      end
    end
    @stays = records.group_by { |r| r["code"] }.map { |code, history| Stay.new(code, history, listings) }
      .sort_by { |r| [ r.date, r.code ] }.reverse
  end
end
