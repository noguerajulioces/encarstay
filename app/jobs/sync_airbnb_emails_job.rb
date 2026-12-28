class SyncAirbnbEmailsJob < ApplicationJob
  queue_as :default
  discard_on ActiveRecord::RecordNotFound

  def perform
    self.class.perform_later if GmailConnection.first&.import_page!
  end
end
