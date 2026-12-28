class Screen < ApplicationRecord
  PAIRING_TTL = 10.minutes

  belongs_to :property, optional: true
  scope :paired, -> { where.not(property_id: nil) }
  scope :pending, -> { where(property_id: nil) }

  normalizes :label, with: ->(label) { label.strip.presence }
  validates :corrected_name, length: { maximum: 32 }, format: { with: Welcome::FIRST_NAME }, allow_nil: true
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

  def reload(...)
    @scheduled_welcome = nil
    super
  end

  def display_version
    Digest::SHA256.hexdigest([ cache_key_with_version, property&.cache_key_with_version,
      welcome&.to_h, Date.current ].to_json)
  end

  def welcome
    name = current_correction
    name ? scheduled_welcome.with(first_name: name) : scheduled_welcome
  end

  def current_correction
    corrected_name if corrected_name.present? && correction_until&.future? && current_key && current_key == welcome_key
  end

  def current_key
    identity = scheduled_welcome&.identity
    Digest::SHA256.hexdigest(identity) if identity
  end

  def correct_name(name, expected_key)
    return false unless current_key && current_key == expected_key
    update(corrected_name: name.to_s.strip.presence, welcome_key: current_key, correction_until: welcome.departure)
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
    if correction_until&.past?
      update!(corrected_name: nil, correction_until: nil, welcome_key: nil)
    end
    update_column(:last_seen_at, Time.current) if !last_seen_at || last_seen_at < 30.seconds.ago
  end

  private
    def scheduled_welcome
      @scheduled_welcome ||= Welcome.for(property) if property&.active?
    end
end
