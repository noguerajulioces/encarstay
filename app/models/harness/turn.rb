class Harness::Turn < ApplicationRecord
  ROUTE_ERROR = "La conexión original ya no está disponible. Revisá el destino y enviá un mensaje nuevo."

  belongs_to :conversation, touch: true
  belongs_to :user
  belongs_to :credential, optional: true
  has_many :proposals

  attr_readonly :credential_id, :credential_version, :model_id

  enum :status, %w[ queued running completed failed ].index_with(&:itself)
  normalizes :prompt, with: ->(text) { text.strip }
  validates :prompt, presence: true, length: { maximum: 4000, too_long: "no puede superar los %{count} caracteres" }
  validates :request_id, format: { with: /\A[\da-f]{8}(?:-[\da-f]{4}){3}-[\da-f]{12}\z/i, message: "no es válida" }
  validates :role, inclusion: { in: Harness::Bot::ROLES }

  after_commit :enqueue_reply, on: %i[ create update ], if: :queued?

  def history
    conversation.turns.completed.where(id: ...id).includes(:proposals).order(id: :desc).limit(6).reverse
  end

  def retryable?
    (failed? || (!completed? && updated_at < 5.minutes.ago)) && !conversation.turns.where("id > ?", id).exists?
  end

  def routable?
    current_credential.present?
  end

  def chat
    connection = current_credential || raise(Harness::Assistant::Error, ROUTE_ERROR)
    connection.chat(role:, model_id:)
  end

  def expire_if_unroutable!
    update!(status: :failed, error_message: ROUTE_ERROR) if retryable? && !routable?
  end

  def retry!
    with_lock do
      retryable? && routable? && update!(status: :queued, error_message: nil, updated_at: Time.current)
    end
  end

  private
    def current_credential
      return unless credential_id

      connection = Harness::Credential.uncached { Harness::Credential.find_by(id: credential_id, lock_version: credential_version) }
      connection if connection&.supports?(role:, model_id:)
    end

    def enqueue_reply
      Harness::ReplyJob.perform_later(id) || raise(ActiveJob::EnqueueError)
    rescue StandardError => error
      Rails.logger.error("Harness::Turn #{id} enqueue failed (#{error.class})")
      update!(status: :failed, error_message: "No se pudo enviar el pedido. Volvé a intentarlo.")
    end
end
