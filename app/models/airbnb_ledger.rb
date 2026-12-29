require "csv"

# One complete export per period. Never sum overlapping snapshots or Gmail estimates.
class AirbnbLedger < ApplicationRecord
  COHOST = "Cobro como coanfitrión"
  TYPES = [ "Reserva", COHOST, "Ajuste de la resolución", "Cobro de la resolución", "Tarifa de cancelación" ].freeze
  FEES = { "cleaning" => "Tarifa de limpieza", "service" => "Tarifa por servicio",
    "pets" => "Tarifa por mascotas", "tax" => "Impuestos liquidados por Airbnb", "gross" => "Ingresos brutos" }.freeze

  def self.latest
    order(ends_on: :desc, starts_on: :asc).first
  end

  # bin/rails runner 'AirbnbLedger.import!(STDIN)' < transactions.csv
  def self.import!(io)
    groups = []
    CSV.parse(io.read.force_encoding("UTF-8").delete_prefix("\uFEFF"), headers: true, skip_blanks: true) do |row|
      raise ArgumentError unless row["Moneda"] == "USD"
      date = Date.strptime(row.fetch("Fecha"), "%m/%d/%Y").iso8601
      kind = row.fetch("Tipo")
      if kind == "Payout"
        raise ArgumentError if row["Monto"].present?
        groups << { "date" => date, "paid" => cents(row["Cobrado"]), "lines" => [] }
      else
        raise ArgumentError unless groups.any? && TYPES.include?(kind) && row["Cobrado"].blank?
        raise ArgumentError unless row["Código de confirmación"].present? && row["Anuncio"].present? && row["Año de ingresos"] == date.first(4)
        line = FEES.transform_values { |field| cents(row.fetch(field).presence || "0") }
        groups.last["lines"] << line.merge("date" => date, "kind" => kind, "amount" => cents(row["Monto"]),
          "code" => row["Código de confirmación"], "listing" => row["Anuncio"],
          "check_in" => row["Fecha de inicio"], "check_out" => row["Fecha de finalización"])
      end
    end
    raise ArgumentError if groups.empty?
    groups.each do |payment|
      lines = payment["lines"]
      raise ArgumentError, "Pago sin conciliar" unless lines.any? && lines.sum { |l| l["amount"] } == payment["paid"]
    end
    first, last = groups.flat_map { |p| p["lines"].pluck("date") }.minmax
    find_or_initialize_by(starts_on: first, ends_on: last).tap do |ledger|
      raise ArgumentError, "Exportación incompleta" if ledger.persisted? && ledger.lines.size > groups.sum { |g| g["lines"].size }
      ledger.update!(payments: groups)
    end
  end

  def self.cents(value)
    raise ArgumentError unless value&.match?(/\A-?\d+(?:[.,]\d{1,2})?\z/)
    (BigDecimal(value.tr(",", ".")) * 100).to_i
  end
  private_class_method :cents

  def lines
    payments.flat_map { |p| p["lines"] }
  end

  def paid
    payments.sum { |p| p["paid"] }
  end

  def combined(rows = lines)
    rows.sum { |line| line["kind"] == COHOST ? 0 : line["amount"] }
  end

  def reconciles?(statement)
    rows = lines.select { |l| l["date"].between?(statement.starts_on.iso8601, statement.ends_on.iso8601) }
    rows.any? && rows.sum { |l| l["amount"] } == statement.summary["total"] && combined(rows) == statement.combined_estimate
  end
end
