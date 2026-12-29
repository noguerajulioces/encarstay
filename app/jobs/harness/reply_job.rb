class Harness::ReplyJob < ApplicationJob
  queue_as :default
  around_perform { |_, perform| Harness.without_query_logging(&perform) }

  def perform(turn_id)
    turn = Harness::Turn.queued.find_by(id: turn_id)
    return unless turn

    turn.running!
    version = turn.lock_version
    result = Harness::Assistant.reply(turn)

    Harness::Turn.transaction do
      turn.update!(status: :completed, answer: result.fetch(:answer))
      turn.proposals.create!(result.fetch(:proposals))
    end
  rescue ActiveRecord::StaleObjectError
    nil
  rescue StandardError => error
    raise unless version

    Rails.logger.error("Harness::Turn #{turn_id} reply failed (#{error.class})")
    message = error.is_a?(Harness::Assistant::Error) ? error.message : "No se pudo completar el pedido. Volvé a intentarlo."
    Harness::Turn.running.where(id: turn_id, lock_version: version)
      .update_all(status: :failed, error_message: message, updated_at: Time.current)
  end
end
