require "test_helper"
require "active_support/testing/constant_stubbing"

class Harness::ReplyJobTest < ActiveJob::TestCase
  include ActiveSupport::Testing::ConstantStubbing

  setup do
    @user = users(:admin)
    @credential = Harness::Credential.create!(provider: "anthropic", name: "Editorial", api_key: "local-test")
    @bot = @user.harness_bots.create!(name: "Blog", role: "writing", instructions: "Usá voseo.",
      credential: @credential, model_id: "claude-sonnet-5-6")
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
    assert @credential.reload.active?
    with_assistant(->(_) { flunk "a deleted user's work reached the provider" }) do
      Harness::ReplyJob.perform_now(delayed.id)
    end
  end

  test "changing the bot cannot reroute a queued request or its retry" do
    replacement = Harness::Credential.create!(provider: "openai", name: "Nuevo", api_key: "other-key")
    @bot.update!(credential: replacement, model_id: "gpt-5.4-mini")
    @bot.destroy!
    provider = Class.new do
      def self.fetch(id)
        raise KeyError unless id == "anthropic"
        self
      end

      def self.supports?(role:, model_id:)
        role == "writing" && model_id == "claude-sonnet-5-6"
      end

      def self.chat(api_key:, role:, model_id:)
        raise "Unexpected credential" unless api_key == "local-test"
        "#{role} / #{model_id}"
      end
    end
    stub_const(Harness, :Provider, provider) do
      with_assistant(->(turn) { result(turn.chat) }) do
        @turn.failed!
        assert @turn.retry!
        Harness::ReplyJob.perform_now(@turn.id)
      end
    end
    assert_equal "writing / claude-sonnet-5-6", @turn.reload.answer
  end

  test "rotated and revoked credentials stop queued jobs and retries" do
    @credential.update!(api_key: "replacement")
    second = @user.harness_conversations.new.ask!(bot: @bot.reload, prompt: "Otro", request_id: SecureRandom.uuid)
    with_assistant(->(turn) { result(turn.chat) }) do
      [ @turn, second ].each do |turn|
        @credential.revoke! if turn == second
        Harness::ReplyJob.perform_now(turn.id)
        assert_equal "failed", turn.reload.status
        assert_match(/conexión/, turn.error_message)
        refute turn.routable?
        assert_no_enqueued_jobs { refute turn.retry! }
      end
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

  test "a scheduled request retries once after five minutes and then reports the failure" do
    scheduled = schedule
    with_assistant(->(_) { raise Harness::Assistant::Error, "Llegaste al límite del proveedor." }) do
      assert_enqueued_with(job: Harness::ReplyJob, args: [ scheduled.id ], at: 5.minutes.from_now) do
        freeze_time { Harness::ReplyJob.perform_now(scheduled.id) }
      end
      assert_equal [ "queued", 2 ], scheduled.reload.values_at(:status, :attempts)
      assert_no_enqueued_jobs { Harness::ReplyJob.perform_now(scheduled.id) }
    end
    assert_equal [ "failed", "Llegaste al límite del proveedor." ], scheduled.reload.values_at(:status, :error_message)
  end

  test "a failed attempt that used up the budget is not paid for again" do
    scheduled = schedule
    @user.harness_usages.create!(model_id: "x", cost_micros: 10_000_000)
    with_assistant(->(_) { raise "caída" }) { Harness::ReplyJob.perform_now(scheduled.id) }
    assert_equal "failed", scheduled.reload.status
  end

  test "a recovered retry leaves no trace of the first error" do
    scheduled = schedule
    replies = [ -> { raise "caída" }, -> { result("Recuperado") } ]
    with_assistant(->(_) { replies.shift.call }) { 2.times { Harness::ReplyJob.perform_now(scheduled.id) } }
    assert_equal [ "completed", nil ], scheduled.reload.values_at(:status, :error_message)
  end

  test "an interrupted request resumes once by itself and then fails with a retry action" do
    @turn.running!
    Harness::ScheduleJob.perform_now
    assert_equal "running", @turn.reload.status
    travel 11.minutes
    assert_enqueued_jobs(1, only: Harness::ReplyJob) { 2.times { Harness::ScheduleJob.perform_now } }
    assert_equal [ "queued", 2 ], @turn.reload.values_at(:status, :attempts)
    @turn.running!
    travel 11.minutes
    assert_no_enqueued_jobs(only: Harness::ReplyJob) { Harness::ScheduleJob.perform_now }
    assert_equal "failed", @turn.reload.status
    assert_match(/interrumpió/, @turn.error_message)
    assert_predicate @turn, :retryable?
  end

  private
    def schedule
      @user.harness_routines.create!(name: "Notas", prompt: "Escribí", days: [ 1 ], hour: 7, bot: @bot).run_now!
    end

    def with_assistant(reply, &block)
      assistant = Class.new(Harness::Assistant)
      assistant.define_singleton_method(:reply) { |turn| reply.call(turn) }
      stub_const(Harness, :Assistant, assistant, &block)
    end

    def result(title)
      { answer: title, proposals: [ { kind: "article", data: { "title" => title } } ] }
    end
end
