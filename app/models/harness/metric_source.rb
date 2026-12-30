class Harness::MetricSource < ApplicationRecord
  CLIENTS = { "plausible" => Harness::Plausible, "search_console" => Harness::SearchConsole }.freeze
  NAMES = CLIENTS.keys.freeze

  self.filter_attributes += [ :encrypted_secret ]

  validates :name, inclusion: { in: NAMES }, uniqueness: true

  # Saves the secret only after the service answered with it.
  def self.connect!(name, secret:)
    raise Harness::Metrics::Error, "Ingresá una clave válida, sin espacios." unless secret.to_s.match?(/\A[!-~]{1,2048}\z/)

    source = find_or_initialize_by(name:)
    source.secret = secret
    source.update!(property: source.client.verify_property, failed_at: nil)
    source
  end

  def read
    pages = client.pages
    update!(failed_at: nil) if failed?
    pages
  rescue Harness::Metrics::Error, ActiveSupport::MessageEncryptor::InvalidMessage => error
    Rails.logger.error("Harness::MetricSource #{name} read failed (#{error.class})")
    update!(failed_at: Time.current)
    nil
  end

  def client
    CLIENTS.fetch(name).new(secret, property)
  end

  def failed?
    failed_at?
  end

  def secret=(value)
    self.encrypted_secret = encryptor.encrypt_and_sign(value, purpose: name)
  end

  def serializable_hash(options = nil)
    super.except("encrypted_secret")
  end

  private
    def secret
      encryptor.decrypt_and_verify(encrypted_secret, purpose: name)
    end

    def encryptor
      key = Rails.application.key_generator.generate_key("harness-metric-source-v1", 32)
      ActiveSupport::MessageEncryptor.new(key, cipher: "aes-256-gcm", serializer: :json)
    end
end
