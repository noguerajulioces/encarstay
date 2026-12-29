require "csv"

# Private reservation history. Never use archived names for TV greetings.
class AirbnbGuestName < ApplicationRecord
  self.filter_attributes += [ :name ]

  def self.remember(code, name, at:)
    return if name.blank?
    guest = find_or_initialize_by(code:)
    return if guest.source == "csv" || (guest.confirmed_at && guest.confirmed_at > at)
    return if guest.confirmed_at == at && guest.name.to_s.length >= name.length
    guest.update!(name:, source: "gmail", confirmed_at: at)
  end

  # bin/rails runner 'puts AirbnbGuestName.import!(STDIN)' < airbnb.csv
  def self.import!(io)
    known = AirbnbLedger.latest.lines.pluck("code").to_set
    names = {}
    CSV.new(io, headers: true, encoding: "UTF-8", header_converters: ->(h) { h.delete_prefix("\uFEFF") }).each do |row|
      code = row.fetch("Código de confirmación").to_s.strip.upcase
      name = row.fetch("Huésped").to_s.squish
      next if name.empty? || !known.include?(code)
      raise ArgumentError, "Hay nombres diferentes para una reserva" if names.key?(code) && names[code] != name
      names[code] = name
    end
    raise ArgumentError, "No hay reservas coincidentes" if names.empty?
    transaction do
      names.each do |code, name|
        find_or_initialize_by(code:).update!(name:, source: "csv")
      end
    end
    names.size
  end
end
