class Harness::Turn < ApplicationRecord
  MAX_ATTEMPTS = 2
  RETRY_DELAY = 5.minutes
  INTERRUPTED_AFTER = 10.minutes
  ROUTE_ERROR = "La conexión original ya no está disponible. Revisá el destino y enviá un mensaje nuevo."

  belongs_to :conversation, touch: true
  belongs_to :user
  belongs_to :credential, optional: true
  belongs_to :routine, optional: true
  has_many :proposals

  scope :scheduled, -> { where.not(routine_id: nil) }
  scope :interrupted, -> { where(status: %i[ queued running ], updated_at: ..INTERRUPTED_AFTER.ago) }

  attr_readonly :credential_id, :credential_version, :model_id

  enum :status, %w[ queued running completed failed ].index_with(&:itself)
  normalizes :prompt, with: ->(text) { text.strip }
  validates :prompt, presence: true, length: { maximum: 4000, too_long: "no puede superar los %{count} caracteres" }
  validates :request_id, format: { with: /\A[\da-f]{8}(?:-[\da-f]{4}){3}-[\da-f]{12}\z/i, message: "no es válida" }
  validates :role, inclusion: { in: Harness::Bot::ROLES }

  after_commit :enqueue_reply, on: %i[ create update ], if: :queued?

  def self.recover_interrupted
    interrupted.find_each(&:recover!)
  end

  def scheduled?
    routine_id?
  end

  def history
    conversation.turns.completed.where(id: ...id).includes(:proposals).order(id: :desc).limit(6).reverse
  end

  def retryable?
    (failed? || (!completed? && updated_at < 5.minutes.ago)) && !conversation.turns.where("id > ?", id).exists?
  end

  def routable?
    current_credential.present?
  end

  def searches?
    credential.present? && credential.searches?(role:, model_id:)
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
      retryable? && routable? && update!(status: :queued, attempts: 1, error_message: nil, updated_at: Time.current)
    end
  end

  # A deploy or a crash can cut an answer short without anybody watching.
  def recover!
    with_lock do
      next unless self.class.interrupted.exists?(id)

      if attempts < MAX_ATTEMPTS && routable?
        update!(status: :queued, attempts: attempts + 1)
      else
        update!(status: :failed, error_message: "El pedido se interrumpió. Volvé a intentarlo.")
      end
    end
  end

  def fail_attempt(message, version:)
    attempt = self.class.running.where(id:, lock_version: version)
    if scheduled? && attempts < MAX_ATTEMPTS && !user.harness_budget.exhausted?
      retried = attempt.update_all(status: :queued, attempts: attempts + 1, updated_at: Time.current)
      Harness::ReplyJob.set(wait: RETRY_DELAY).perform_later(id) if retried.positive?
    else
      attempt.update_all(status: :failed, error_message: message, updated_at: Time.current)
    end
  end

  # Kept with the answer, so the host can compare what the bot says with what was measured.
  def measure
    self.metrics = Harness::Metrics.new.to_h
  end

  def track(message)
    Harness::Usage.record!(self, message)
  end

  def keep(items)
    items = Harness::Proposal.unseen(items, user:) if scheduled?
    proposals.create!(items)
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
