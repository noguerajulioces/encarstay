class Admin::DashboardController < Admin::BaseController
  def show
    if turbo_frame_request_id == "sync_notifications"
      return render partial: "notifications", locals: { notifications: SyncNotifications.new(Current.user) }
    end

    @properties = Property.active.alphabetically.with_attached_photos.with_attached_airbnb_cover
      .includes(:calendar_sources, :screens).to_a
    @today = Date.current
    @agenda = AirbnbAgenda.new(@properties, @today..(@today + 6))
    @screens = @properties.flat_map(&:screens)
    @linked_count = @properties.count(&:airbnb_url)
    @notifications = SyncNotifications.new(Current.user, properties: @properties)
  end
end
