require "test_helper"
require "support/harness_routines"

class Harness::RoutineTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include HarnessRoutines

  setup { travel_to Time.zone.local(2026, 12, 29, 10) } # Tuesday

  test "the next run follows the chosen days and hour in Paraguay" do
    assert_equal Time.zone.local(2027, 1, 4, 7), routine(days: [ 1 ]).next_run_at
    assert_equal Time.zone.local(2027, 1, 1, 9), routine(days: [ "", "5", "2" ], hour: 9).next_run_at
    assert_equal Time.zone.local(2026, 12, 29, 11), routine(days: (1..7).to_a, hour: 11).next_run_at
    assert_equal Time.zone.local(2026, 12, 30, 10), routine(days: (1..7).to_a, hour: 10).next_run_at
  end

  test "a routine needs a day, an hour and a connected bot that can draft" do
    unconnected = Harness::Bot.create!(user: users(:admin), name: "Suelto", role: "writing", instructions: "Escribí.")
    chatty = Harness::Bot.create!(user: users(:admin), name: "Charla", role: "assistant", instructions: "Ayudá.")
    foreign = User.create!(name: "Ana", email: "ana@example.org", password: "secret123", password_confirmation: "secret123")
    draft = Harness::Routine.new(user: users(:admin), days: [ "9" ], hour: 25)
    assert_not draft.valid?
    assert_equal %i[ bot days hour name prompt ], draft.errors.attribute_names.uniq.sort
    [ unconnected, chatty, connected_bot(user: foreign) ].each do |bot|
      draft.bot = bot
      assert_not draft.valid?
      assert draft.errors.include?(:bot)
    end
  end

  test "a due routine asks its bot once and moves on, however often the clock ticks" do
    task = routine
    travel_to Time.zone.local(2027, 1, 4, 7, 5)
    stale = Harness::Routine.find(task.id)
    assert_enqueued_jobs 1, only: Harness::ReplyJob do
      Harness::Routine.start_due
      Harness::Routine.start_due
      stale.start_due!
    end
    turn = task.turns.sole
    assert_equal [ "Buscá eventos.", "research", 1 ], turn.values_at(:prompt, :role, :attempts)
    assert_equal "Eventos de la semana", turn.conversation.title
    assert_equal Time.zone.local(2027, 1, 11, 7), task.reload.next_run_at
  end

  test "after a long outage it runs once instead of catching up" do
    task = routine(days: (1..7).to_a)
    travel_to Time.zone.local(2027, 1, 20, 12)
    2.times { Harness::Routine.start_due }
    assert_equal 1, task.turns.count
    assert_equal Time.zone.local(2027, 1, 21, 7), task.reload.next_run_at
  end

  test "a paused routine waits, and resuming never fires the runs it missed" do
    task = routine
    task.pause!
    travel_to Time.zone.local(2027, 1, 5, 9)
    Harness::Routine.start_due
    task.resume!
    Harness::Routine.start_due
    assert_empty task.turns
    assert_equal Time.zone.local(2027, 1, 11, 7), task.reload.next_run_at
  end

  test "one broken routine does not stop the others" do
    broken, healthy = routine, routine(name: "Otra")
    broken.update_column(:prompt, "")
    travel_to Time.zone.local(2027, 1, 4, 7)
    Harness::Routine.start_due
    assert_empty broken.turns
    assert_equal 1, healthy.turns.count
  end

  test "a missing key, an unknown price or a spent budget hold the run until solved" do
    task = routine
    travel_to Time.zone.local(2027, 1, 4, 7)
    @credential.revoke!
    assert_held task, :key

    fresh = @credential = Harness::Credential.create!(provider: "anthropic", name: "Nueva", api_key: "other-test")
    task.bot.update!(credential: fresh, model_id: "claude-sonnet-5-6")
    users(:admin).harness_usages.create!(model_id: "x", cost_micros: 10_000_000)
    assert_held task, :budget

    users(:admin).harness_budget.update!(limit: "10,01")
    Harness::Routine.start_due
    assert_equal 1, task.turns.count

    writer = connected_bot("writing").tap { |bot| bot.update!(model_id: "claude-sin-precio") }
    unpriced = users(:admin).harness_routines.new(name: "Notas", prompt: "Escribí", days: [ 1 ], hour: 7, bot: writer)
    assert_equal :price, unpriced.blocker
  end

  test "only spending from this month counts, and deleting a chat does not refund it" do
    travel_to Time.zone.local(2027, 1, 1, 0, 30)
    admin = users(:admin)
    turn = routine.run_now!
    admin.harness_usages.create!(model_id: "x", cost_micros: 9_000_000, created_at: 1.hour.ago)
    admin.harness_usages.create!(model_id: "x", cost_micros: 250_000, turn:)
    admin.harness_usages.create!(model_id: "x", cost_micros: nil)
    turn.conversation.destroy!
    assert_in_delta 0.25, Harness::Budget.find_or_initialize_by(user: admin).spent
  end

  test "running again by hand does not overlap a run in progress" do
    task = routine
    assert_difference("Harness::Turn.count", 1) { 2.times { task.run_now! } }
    task.last_turn.failed!
    assert_difference("Harness::Turn.count", 1) { task.run_now! }
    assert_equal Time.zone.local(2027, 1, 4, 7), task.reload.next_run_at
  end

  test "Agenda is told which events and places are already loaded or proposed" do
    GuideEntry.attractions.create!(title_es: "Ruinas de Trinidad", area: "Trinidad")
    GuideEntry.events.create!(title_es: "Expo Itapúa", starts_at: 5.days.from_now)
    task = routine
    deliver(task, attraction_data, kind: "attraction")
    assert_equal [ "Expo Itapúa", "Ruinas de Trinidad", "Molino de Hohenau" ], Harness::Catalog.new(task.run_now!).to_a.pluck(:titulo)
  end

  test "the writer gets the next published event without a note, never the same one twice" do
    events = [ 9, 5 ].map do |days|
      GuideEntry.events.create!(title_es: "Evento #{days}", starts_at: days.days.from_now, published: true)
    end
    GuideEntry.events.create!(title_es: "Borrador", starts_at: 1.day.from_now)
    task = routine("writing")
    chosen = 3.times.map { task.run_now!.tap(&:completed!).reference["event_id"] }
    assert_equal [ events.last.id, events.first.id, nil ], chosen
  end

  test "SEO gets the next draft without metadata and skips a version it already reviewed" do
    draft = posts(:borrador)
    task = routine("seo")
    assert_equal draft.id, task.run_now!.tap(&:completed!).reference["post_id"]
    assert_empty task.run_now!.tap(&:completed!).reference
    draft.update!(title_es: "Otro título")
    assert_equal draft.id, task.run_now!.tap(&:completed!).reference["post_id"]
  end

  test "deleting a routine keeps the drafts it left" do
    task = routine
    proposal = deliver(task, event_data).proposals.sole
    task.destroy!
    assert_equal [ proposal ], users(:admin).harness_inbox.to_a
  end

  private
    def assert_held(task, reason)
      Harness::Routine.start_due
      assert_equal reason, Harness::Routine.find(task.id).blocker
      assert_empty task.turns
      assert_equal Time.zone.local(2027, 1, 4, 7), task.reload.next_run_at
    end
end
