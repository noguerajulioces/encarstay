require "test_helper"

class Harness::ConversationTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @user = users(:admin)
    @conversation = @user.harness_conversations.new
    @other = User.create!(email: "other@test.invalid", name: "Otra", password: "secret123", password_confirmation: "secret123")
    @credential = Harness::Credential.create!(provider: "anthropic", name: "Editorial", api_key: "local-test")
    @bot = @user.harness_bots.create!(role: "writing", name: "Blog", instructions: "Usá voseo.",
      credential: @credential, model_id: "claude-sonnet-5-6")
  end

  test "every team starts with three profiles and only includes its own custom bots" do
    assert_equal [ "research", "writing", "seo", @bot.id.to_s ], Harness::Bot.team_for(@user).map(&:key)
    assert_equal [ "Agenda local", "Redacción", "SEO y GEO" ], Harness::Bot.team_for(@other).map(&:name)
    assert_not @user.harness_bots.new(role: "admin", name: "Admin", instructions: "Publicá").valid?
    assert_not @user.harness_bots.new(role: "assistant", name: "Mi bot", instructions: " ").valid?
    assert_raises(ActiveRecord::RecordNotFound) do
      @other.harness_conversations.new.ask!(bot: @bot, prompt: "Hola", request_id: SecureRandom.uuid)
    end
  end

  test "invalid prompts never enqueue work or leave an empty conversation" do
    assert_no_enqueued_jobs do
      assert_no_difference "Harness::Conversation.count" do
        [ "  ", "a" * 4001 ].each do |prompt|
          assert_raises(ActiveRecord::RecordInvalid) do
            @conversation.ask!(bot: @bot, prompt:, request_id: SecureRandom.uuid)
          end
        end
      end
    end
  end

  test "missing, edited or unconfirmed routes never send or create a conversation" do
    defaults = Harness::Bot.team_for(@user)
    replacement = Harness::Credential.create!(provider: "openai", name: "Equipo", api_key: "other")
    original = @bot.route_token
    Harness::Bot.find(@bot.id).update!(credential: replacement, model_id: "gpt-5.4-mini")
    assert_no_enqueued_jobs do
      assert_no_difference [ "Harness::Conversation.count", "Harness::Turn.count" ] do
        [ [ defaults.first, nil ], [ @bot, original ], [ @bot, "" ] ].each do |bot, expected_route|
          assert_raises(Harness::Conversation::ConfigurationError) do
            @conversation.ask!(bot:, expected_route:, prompt: "Privado", request_id: SecureRandom.uuid)
          end
        end
      end
    end
    @bot.reload
    @bot.instructions = "Sin guardar"
    turn = @conversation.ask!(bot: @bot, prompt: "Privado", request_id: SecureRandom.uuid)
    assert_equal [ replacement.id, 0, "gpt-5.4-mini", "Usá voseo." ],
      turn.values_at(:credential_id, :credential_version, :model_id, :instructions)
  end

  test "rotation invalidates an open form and the original retry but preserves duplicate request IDs" do
    old = @bot.route_token
    request_id = SecureRandom.uuid
    turn = @conversation.ask!(bot: @bot, prompt: "Primero", request_id:, expected_route: old)
    turn.failed!
    assert turn.routable?
    @credential.update!(api_key: "replacement")
    assert_no_enqueued_jobs do
      assert_equal turn, @conversation.ask!(bot: @bot, prompt: "Duplicado", request_id:, expected_route: old)
      assert_raises(ActiveRecord::RecordNotFound) do
        @conversation.ask!(bot: Harness::Bot.team_for(@other).first, prompt: "Duplicado", request_id:)
      end
      assert_raises(Harness::Conversation::ConfigurationError) do
        @conversation.ask!(bot: @bot, prompt: "Segundo", request_id: SecureRandom.uuid, expected_route: old)
      end
      assert turn.retryable?
      refute turn.routable?
      refute turn.retry!
    end
    fresh = @conversation.ask!(bot: @bot.reload, prompt: "Segundo", request_id: SecureRandom.uuid)
    assert_equal 1, fresh.credential_version
    assert fresh.routable?
  end

  test "pre-migration messages remain in the history and cannot be routed to a new key" do
    @conversation.update!(title: "Historial")
    legacy = @conversation.turns.create!(user: @user, status: :failed, bot_key: "research", role: "research",
      bot_name: "Agenda local", prompt: "Mensaje anterior", request_id: SecureRandom.uuid)
    assert legacy.retryable?
    refute legacy.routable?
    refute legacy.retry!
    assert_raises(Harness::Assistant::Error) { legacy.chat }
    legacy.update!(status: :completed, answer: "Respuesta anterior")
    turn = @conversation.ask!(bot: @bot, prompt: "Continuá", request_id: SecureRandom.uuid)
    assert_equal [ "Respuesta anterior" ], turn.history.map(&:answer)
  end

  test "a lost job only stops blocking a new send after the timeout and a change of key" do
    stuck = @conversation.ask!(bot: @bot, prompt: "Primer pedido", request_id: SecureRandom.uuid)
    stuck.running!
    travel 6.minutes do
      assert_raises(Harness::Conversation::Busy) do
        @conversation.ask!(bot: @bot, prompt: "Otro", request_id: SecureRandom.uuid)
      end
    end
    @credential.update!(api_key: "replacement")
    assert_raises(Harness::Conversation::Busy) do
      @conversation.ask!(bot: @bot, prompt: "Otro", request_id: SecureRandom.uuid)
    end
    travel 6.minutes do
      fresh = @conversation.ask!(bot: @bot, prompt: "Otro", request_id: SecureRandom.uuid)
      assert_equal fresh, @conversation.active_turn
      assert_raises(ActiveRecord::StaleObjectError) { stuck.update!(answer: "Tarde", status: :completed) }
      assert stuck.reload.failed?
      assert_nil stuck.answer
    end
  end

  test "a replayed first request returns the original turn before and after completion" do
    request_id = SecureRandom.uuid
    turn = @conversation.ask!(bot: @bot, prompt: "Escribí sobre\n enero", request_id:)
    assert_enqueued_with job: Harness::ReplyJob, args: [ turn.id ]
    assert_equal "Escribí sobre enero", @conversation.title
    assert_equal turn, @conversation.active_turn
    @bot.update!(instructions: "Usá portugués.")
    assert_equal "Usá voseo.", turn.reload.instructions
    assert_raises(Harness::Conversation::Busy) do
      @conversation.ask!(bot: @bot, prompt: "Otro", request_id: SecureRandom.uuid)
    end
    assert_no_enqueued_jobs do
      assert_no_difference [ "Harness::Turn.count", "Harness::Conversation.count" ] do
        assert_equal turn, @user.harness_conversations.new.ask!(bot: @bot, prompt: "Repetido", request_id:)
        turn.update!(status: :completed, answer: "Listo")
        assert_equal turn, @conversation.ask!(bot: @bot, prompt: "Repetido", request_id:)
      end
    end
    other_bot = Harness::Bot.team_for(@other).first
    other_bot.update!(credential: @credential, model_id: "claude-sonnet-5-6")
    another = @other.harness_conversations.new.ask!(bot: other_bot, prompt: "Otro pedido", request_id:)
    assert_equal @other, another.conversation.user
  end

  test "a handoff remembers the last six successful turns in order and skips other conversations" do
    7.times do |number|
      turn = @conversation.ask!(bot: @bot, prompt: "Idea #{number}", request_id: SecureRandom.uuid)
      turn.update!(status: :completed, answer: "Respuesta #{number}")
    end
    @user.harness_conversations.new.ask!(bot: @bot, prompt: "Tema aparte", request_id: SecureRandom.uuid).completed!
    failure = @conversation.ask!(bot: @bot, prompt: "Pregunta fallida", request_id: SecureRandom.uuid)
    failure.failed!
    seo = Harness::Bot.team_for(@user).find { |bot| bot.role == "seo" }
    seo.update!(credential: @credential, model_id: "claude-sonnet-5-6")
    next_turn = @conversation.ask!(bot: seo, prompt: "¿Qué mejoramos?", request_id: SecureRandom.uuid)
    assert_equal "seo", next_turn.role
    assert_equal [ "Idea 1", "Idea 2", "Idea 3", "Idea 4", "Idea 5", "Idea 6" ], next_turn.history.map(&:prompt)
    assert_not failure.retryable?
    assert_no_enqueued_jobs { failure.retry! }
  end
end
