class Admin::GmailSyncsController < Admin::BaseController
  def create
    SyncAirbnbEmailsJob.perform_later if GmailConnection.exists?
    SyncAirbnbIncomeJob.perform_later if GmailConnection.exists?
    redirect_to admin_integrations_path, notice: "Se solicitó la sincronización."
  end
end
