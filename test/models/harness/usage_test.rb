require "test_helper"
require "support/harness_provider"
require "support/harness_routines"

class Harness::UsageTest < ActiveSupport::TestCase
  include HarnessProvider
  include HarnessRoutines

  setup { travel_to Time.zone.local(2026, 12, 29, 10) }

  test "each answer records its tokens, searches and estimated cost, even when it is rejected" do
    turn = routine.run_now!
    respond_with("malformed", search: [])
    Harness::ReplyJob.perform_now(turn.id)
    assert_equal "queued", turn.reload.status
    usage = users(:admin).harness_usages.sole
    assert_equal [ turn, "claude-sonnet-5-6", 10, 5, 1 ], [ usage.turn, *usage.values_at(:model_id, :input_tokens, :output_tokens, :searches) ]
    assert_equal 10_000 + 10 * 2 + 5 * 10, usage.cost_micros
  end

  test "a scheduled bot learns what is already loaded and that nobody can answer" do
    GuideEntry.events.create!(title_es: "Festival de invierno", starts_at: 3.days.from_now)
    GuideEntry.events.create!(title_es: "Evento viejo", starts_at: 3.days.ago)
    task = routine
    deliver(task, event_data).proposals.sole.dismiss!
    respond_with({ answer: "Nada nuevo.", proposals: [] })
    Harness::ReplyJob.perform_now(task.run_now!.id)
    message = @provider_request["messages"].last.to_json
    assert_includes message, "Festival de invierno"
    assert_includes message, "Festival del río"
    refute_includes message, "Evento viejo"
    assert_includes @provider_request["system"].to_json, "automático"

    respond_with({ answer: "Nada nuevo.", proposals: [] })
    Harness::ReplyJob.perform_now(routine("writing").run_now!.id)
    message = @provider_request["messages"].last.to_json
    assert_includes message, posts(:verano).title_es
    refute_includes message, "event_id"
  end
end
