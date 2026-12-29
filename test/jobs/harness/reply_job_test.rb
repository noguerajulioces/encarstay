require "test_helper"
require "active_support/testing/constant_stubbing"

class Harness::ReplyJobTest < ActiveJob::TestCase
  include ActiveSupport::Testing::ConstantStubbing

  setup do
    @user = users(:admin)
    @bot = @user.harness_bots.create!(name: "Blog", role: "writing", instructions: "Usá voseo.")
    @conversation = @user.harness_conversations.new
    @turn = @conversation.ask!(bot: @bot, prompt: "Escribí sobre música", request_id: SecureRandom.uuid)
  end

  test "duplicate deliveries neither call the provider again nor duplicate proposals" do
    replies = [ result("Primer artículo"), result("Segundo artículo") ]
    with_assistant(->(_) { replies.shift }) do
      2.times { Harness::ReplyJob.perform_now(@turn.id) }
    end
    assert_equal "completed", @turn.reload.status
    assert_equal "Primer artículo", @turn.answer
    assert_equal [ "Primer artículo" ], @turn.proposals.map { |proposal| proposal.data["title"] }
    assert_equal 1, replies.length
    assert_nil @conversation.active_turn
  end

  test "a failed request hides sensitive details and can be retried once" do
    with_assistant(->(_) { raise "sensitive details" }) do
      Harness::ReplyJob.perform_now(@turn.id)
    end
    assert_equal "failed", @turn.reload.status
    assert_equal "No se pudo completar el pedido. Volvé a intentarlo.", @turn.error_message
    assert @turn.retryable?
    assert_enqueued_jobs 1, only: Harness::ReplyJob do
      2.times { @turn.retry! }
    end
    assert_equal "queued", @turn.reload.status
    assert_nil @turn.error_message
    with_assistant(->(_) { result("Recuperado") }) do
      Harness::ReplyJob.perform_now(@turn.id)
    end
    assert_equal "Recuperado", @turn.reload.answer
    assert_not @turn.retryable?
  end

  test "a stale queued turn can be re-enqueued and a late reply cannot replace its retry" do
    travel 6.minutes do
      assert @turn.retryable?
      assert_enqueued_jobs 1 do
        @turn.retry!
        @turn.retry!
      end
    end
    late = lambda do |running|
      assert_equal "running", running.status
      travel 12.minutes do
        @turn.retry!
        with_assistant(->(_) { result("Respuesta reciente") }) do
          Harness::ReplyJob.perform_now(@turn.id)
        end
      end
      result("Respuesta anterior")
    end
    with_assistant(late) { Harness::ReplyJob.perform_now(@turn.id) }
    assert_equal "Respuesta reciente", @turn.reload.answer
    assert_equal [ "Respuesta reciente" ], @turn.proposals.map { |proposal| proposal.data["title"] }
  end

  test "a second proposal for an unauthorized role rolls back the entire result" do
    bad_result = result("No se debe guardar")
    bad_result[:proposals] << { kind: "seo", data: { "excerpt" => "Otro rol" } }
    with_assistant(->(_) { bad_result }) do
      Harness::ReplyJob.perform_now(@turn.id)
    end
    assert_equal "failed", @turn.reload.status
    assert_nil @turn.answer
    assert_empty @turn.proposals
  end

  test "deleting a user clears private work and discards delayed jobs" do
    with_assistant(->(_) { result("Trabajo privado") }) do
      Harness::ReplyJob.perform_now(@turn.id)
    end
    delayed = @conversation.ask!(bot: @bot, prompt: "Seguimos", request_id: SecureRandom.uuid)
    assert_difference({ "Harness::Conversation.count" => -1, "Harness::Bot.count" => -1,
                        "Harness::Turn.count" => -2, "Harness::Proposal.count" => -1 }) do
      @user.destroy!
    end
    with_assistant(->(_) { flunk "a deleted user's work reached the provider" }) do
      Harness::ReplyJob.perform_now(delayed.id)
    end
  end

  test "an unavailable queue leaves a failed turn with a retry action" do
    unavailable_job = Class.new do
      def self.perform_later(id)
        false
      end
    end
    stub_const(Harness, :ReplyJob, unavailable_job) do
      turn = @user.harness_conversations.new.ask!(bot: @bot, prompt: "Otro tema", request_id: SecureRandom.uuid)
      assert_equal "failed", turn.reload.status
      assert turn.retryable?
    end
  end

  private
    def with_assistant(reply, &block)
      assistant = Class.new(Harness::Assistant)
      assistant.define_singleton_method(:reply) { |turn| reply.call(turn) }
      stub_const(Harness, :Assistant, assistant, &block)
    end

    def result(title)
      { answer: title, proposals: [ { kind: "article", data: { "title" => title } } ] }
    end
end
