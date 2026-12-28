class ExternalEvent < ApplicationRecord
  include OccupiesDates
  occupies_dates from: :starts_on, to: :ends_on

  belongs_to :calendar_source

  validates :uid, presence: true
  validates :starts_on, :ends_on, presence: true

  def airbnb_reservation
    AirbnbReservation.for_event(self) if confirmable?
  end

  def airbnb_stay?
    confirmable? && (airbnb_code.present? || summary.to_s.strip.match?(/\A(?:Reserved|Reservad[oa]|Réservé)\z/i))
  end

  def confirmable?
    !blocked? && !raw_payload.to_s.match?(/^STATUS(?:;[^:\r\n]*)?:(?!CONFIRMED\r?$)/i)
  end

  def blocked?
    summary.to_s.match?(/not available|no disponible|blocked/i)
  end

  def reservation_link?
    raw_payload.to_s.gsub(/\r?\n[ \t]/, "").include?("/reservations/")
  end

  def airbnb_code
    codes = raw_payload.to_s.gsub(/\r?\n[ \t]/, "").scan(%r{https://(?:www\.)?airbnb\.com(?:\.py)?/hosting/reservations/details/([a-z0-9]{8,12})\b}i).flatten.uniq
    codes.first.upcase if codes.one?
  end
end
