class Harness::Credential < ApplicationRecord
  self.filter_attributes += [ :encrypted_api_key ]

  scope :active, -> { where(revoked_at: nil) }

  normalizes :name, with: ->(name) { name.strip }
  validates :name, presence: true, length: { maximum: 60 }, uniqueness: { scope: :provider }
  validates :provider, inclusion: { in: ->(_) { Harness::Provider.all.map(&:id) } }
  validate :valid_key, unless: :revoked_at?
  validate :separate_key_and_name, on: :create
  validate :unchanged_identity, on: :update
  after_validation :encrypt_key, if: -> { @api_key }

  def api_key=(value)
    @api_key = value.is_a?(String) ? value : ""
  end

  def selection_token
    [ id, lock_version ].join(":")
  end

  def active?
    !revoked_at? && encrypted_api_key.present?
  end

  def revoke!
    update!(revoked_at: Time.current, encrypted_api_key: nil) unless revoked_at?
  end

  def searches?(role:, model_id:)
    Harness::Provider.fetch(provider).searches?(role:, model_id:)
  end

  def supports?(role:, model_id:)
    active? && Harness::Provider.fetch(provider).supports?(role:, model_id:)
  rescue KeyError
    false
  end

  def chat(role:, model_id:)
    key = encryptor.decrypt_and_verify(encrypted_api_key, purpose: provider) if active?
    raise ActiveSupport::MessageEncryptor::InvalidMessage if key.blank?

    Harness::Provider.fetch(provider).chat(api_key: key, role:, model_id:)
  rescue ActiveSupport::MessageEncryptor::InvalidMessage, KeyError
    raise Harness::Assistant::Error, "No se pudo usar la conexión. Revisá la clave y el proveedor.", cause: nil
  end

  def serializable_hash(options = nil)
    super.except("encrypted_api_key")
  end

  private
    def valid_key
      return if @api_key.nil? && encrypted_api_key.present?

      unless @api_key&.ascii_only? && @api_key.match?(/\A[!-~]{1,1024}\z/)
        errors.add(:base, "Ingresá una clave de API válida, sin espacios.")
      end
    end

    def unchanged_identity
      if revoked_at_in_database
        errors.add(:base, "Esta conexión ya se revocó.")
      elsif will_save_change_to_name? || will_save_change_to_provider?
        errors.add(:base, "El nombre y el proveedor de la conexión son fijos.")
      end
    end

    def separate_key_and_name
      if @api_key.present? && name&.include?(@api_key.strip)
        self.name = nil
        errors.add(:base, "Elegí un nombre sin la clave de API. Los demás administradores pueden verlo.")
      end
    end

    def encrypt_key
      if errors.empty? && !revoked_at?
        self.encrypted_api_key = encryptor.encrypt_and_sign(@api_key, purpose: provider)
      end
      @api_key = nil
    end

    def encryptor
      key = Rails.application.key_generator.generate_key("harness-credential-v1", 32)
      ActiveSupport::MessageEncryptor.new(key, cipher: "aes-256-gcm", serializer: :json)
    end
end
