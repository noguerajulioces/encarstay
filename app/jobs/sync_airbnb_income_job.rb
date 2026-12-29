class SyncAirbnbIncomeJob < ApplicationJob
  limits_concurrency to: 1, key: -> { "airbnb-income" }
  retry_on AirbnbMailbox::TemporaryError, wait: 1.minute, attempts: 3
  discard_on ActiveRecord::RecordNotFound

  def perform
    connection = GmailConnection.first
    return unless connection

    self.class.set(wait: 15.seconds).perform_later if AirbnbIncomeImport.new(connection).advance
  end
end
