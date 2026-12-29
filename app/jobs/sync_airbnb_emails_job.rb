class SyncAirbnbEmailsJob < ApplicationJob
  PAGE_INTERVAL = 30.seconds

  queue_as :default
  limits_concurrency to: 1, key: -> { "airbnb-mailbox" }
  retry_on AirbnbMailbox::TemporaryError, wait: 1.minute, attempts: 3
  discard_on ActiveRecord::RecordNotFound

  def perform
    connection = GmailConnection.first
    return unless connection
    return if connection.started_at && connection.updated_at > PAGE_INTERVAL.ago

    self.class.set(wait: PAGE_INTERVAL).perform_later if connection.import_page!
  end
end
