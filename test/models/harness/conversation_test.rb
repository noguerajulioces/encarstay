require "test_helper"

class Harness::ConversationTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @user = users(:admin)
    @conversation = @user.harness_conversations.new
    @other = User.create!(email: "other@test.invalid", name: "Otra", password: "secret123", password_confirmation: "secret123")
    @bot = @user.harness_bots.create!(role: "writing", name: "Blog", instructions: "Usá voseo.")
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
    next_turn = @conversation.ask!(bot: Harness::Bot.team_for(@user).find { |bot| bot.role == "seo" }, prompt: "¿Qué mejoramos?", request_id: SecureRandom.uuid)
    assert_equal "seo", next_turn.role
    assert_equal [ "Idea 1", "Idea 2", "Idea 3", "Idea 4", "Idea 5", "Idea 6" ], next_turn.history.map(&:prompt)
    assert_not failure.retryable?
    assert_no_enqueued_jobs { failure.retry! }
  end
end
