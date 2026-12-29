class Harness::Turn < ApplicationRecord
  belongs_to :conversation, touch: true
  belongs_to :user
  has_many :proposals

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

  def retry!
    with_lock do
      retryable? && update!(status: :queued, error_message: nil, updated_at: Time.current)
    end
  end

  private
    def enqueue_reply
      Harness::ReplyJob.perform_later(id) || raise(ActiveJob::EnqueueError)
    rescue StandardError => error
      Rails.logger.error("Harness::Turn #{id} enqueue failed (#{error.class})")
      update!(status: :failed, error_message: "No se pudo enviar el pedido. Volvé a intentarlo.")
    end
end
