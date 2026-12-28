class Admin::IntegrationsController < Admin::BaseController
  def index
    @gmail = GmailConnection.first
    @configured = GmailAuthorization.new.configured?
    @properties = Property.active.alphabetically.includes(:calendar_sources)
    @reservations = AirbnbReservation.identified.where("ends_on >= ? OR changed_at IS NOT NULL", Date.current)
      .order(:starts_on).limit(100)
  end
end
