class Screen < ApplicationRecord
  PAIRING_TTL = 10.minutes

  belongs_to :property, optional: true
  scope :paired, -> { where.not(property_id: nil) }
  scope :pending, -> { where(property_id: nil) }

  normalizes :label, with: ->(label) { label.strip.presence }
  validates :label, length: { maximum: 60 }
  validates :pairing_code, format: { with: /\A\d{6}\z/ }, unless: :paired?
  validates :pairing_code, absence: true, if: :paired?

  def self.issue!
    pending.where(created_at: ..PAIRING_TTL.ago).delete_all
    attempts = 0
    begin
      token = SecureRandom.urlsafe_base64(32)
      code = format("%06d", SecureRandom.random_number(1_000_000))
      screen = create!(token_digest: Digest::SHA256.hexdigest(token), pairing_code: code)
      [ screen, token ]
    rescue ActiveRecord::RecordNotUnique
      attempts += 1
      retry if attempts < 5
      raise
    end
  end

  def self.authenticate(token)
    return unless token.is_a?(String) && token.present?
    screen = find_by(token_digest: Digest::SHA256.hexdigest(token))
    screen unless screen&.expired?
  end

  def self.pair!(code:, property:, label:)
    raise ActiveRecord::RecordNotFound unless code.is_a?(String) && code.match?(/\A\d{6}\z/)

    transaction do
      property = Property.active.lock.find(property&.id)
      screen = pending.lock.find_by!(pairing_code: code)
      raise ActiveRecord::RecordNotFound if screen.expired?
      screen.update!(property: property, pairing_code: nil, label: label)
      screen
    end
  end

  def connection_state
    paired? ? "paired" : "waiting"
  end

  def display_version
    [ id, property_id, reload_requested_at&.to_f, property&.updated_at&.to_f ].join("-")
  end

  def paired?
    property_id.present?
  end

  def expired?
    !paired? && created_at <= PAIRING_TTL.ago
  end

  def online?
    last_seen_at.present? && last_seen_at >= 90.seconds.ago
  end

  def seen!
    update_column(:last_seen_at, Time.current) if !last_seen_at || last_seen_at < 30.seconds.ago
  end
end
