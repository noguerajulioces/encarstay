class Admin::DashboardController < Admin::BaseController
  def show
    @properties = Property.active.alphabetically.with_attached_photos.with_attached_airbnb_cover
      .includes(:calendar_sources, :screens).to_a
    @today = Date.current
    @agenda = AirbnbAgenda.new(@properties, @today..(@today + 6))
    @screens = @properties.flat_map(&:screens)
    @linked_count = @properties.count(&:airbnb_url)
    @mail_connected = GmailConnection.exists?
    @mail_fresh = GmailConnection.fresh?
  end
end
