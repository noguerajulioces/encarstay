class Harness::ScheduleJob < ApplicationJob
  queue_as :default
  around_perform { |_, perform| Harness.without_query_logging(&perform) }

  def perform
    Harness::Turn.recover_interrupted
    Harness::Routine.start_due
  end
end
