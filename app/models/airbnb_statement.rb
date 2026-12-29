# Separate snapshots: overlapping reports must never be added to the ledger.
class AirbnbStatement < ApplicationRecord
  FIELDS = %w[ gross adjustments service tax total ].freeze
  validates :starts_on, :ends_on, :issued_on, presence: true
  validate :balanced

  def self.import!(io)
    fields = JSON.parse(io.read).slice("starts_on", "ends_on", "issued_on", "summary", "listings", "months", "types", "methods_breakdown")
    find_or_initialize_by(fields.slice("starts_on", "ends_on", "issued_on")).tap do |report|
      report.update!(fields)
    end
  end

  def after_service
    summary.fetch("gross") + summary.fetch("service") + summary.fetch("tax")
  end

  def possible_distribution
    -types.fetch("Ajuste relativo a los servicios del anfitrión", 0)
  end

  def combined_estimate
    summary.fetch("total") + possible_distribution
  end

  def payouts_by_month
    events = AirbnbIncomeEvent.where(kind: %w[ payout unmatched ]).order(:received_at)
    seen = {}
    events.each_with_object(Hash.new(0)) do |event, result|
      fields = event.details
      next unless fields["total"]
      date = fields["sent_on"]&.to_date || event.received_at.to_date
      next unless date.between?(starts_on, ends_on)
      key = fields["reference"] || [ date, fields["lines"] || event.message_id ]
      next if seen[key]
      seen[key] = true
      result[date.strftime("%Y-%m")] += fields["total"]
    end
  end

  private
    def balanced
      return if starts_on.nil? || ends_on.nil?
      expected = (0..((ends_on.year - starts_on.year) * 12 + ends_on.month - starts_on.month)).map do |i|
        (starts_on >> i).strftime("%Y-%m")
      end
      valid = ends_on >= starts_on && months.keys.sort == expected && [ summary, *listings.values ].all? do |row|
        row.keys.sort == FIELDS.sort && row.values.all?(Integer) && row.except("total").values.sum == row["total"]
      end
      valid &&= FIELDS.all? { |k| listings.values.sum { |l| l.fetch(k) } == summary[k] }
      valid &&= %w[ gross total ].all? { |k| months.values.sum { |m| m.fetch(k) } == summary[k] }
      valid &&= types.values.sum == summary["total"]
      valid &&= methods_breakdown.select { |m| m["currency"] == "USD" }.sum { |m| m.fetch("total") } == summary["total"]
      errors.add(:base, "Las secciones del informe no coinciden") unless valid
    rescue KeyError, TypeError, NoMethodError
      errors.add(:base, "Faltan datos del informe")
    end
end
