class Admin::IntegrationsController < Admin::BaseController
  PAGE_SIZE = 10

  def index
    @gmail = GmailConnection.first
    @configured = GmailAuthorization.new.configured?
    @properties = Property.active.alphabetically.includes(:calendar_sources)
    @property_names = @properties.group_by(&:cover_listing_id).filter_map do |listing, homes|
      [ listing, homes.first.name ] if listing && homes.one?
    end.to_h

    stays = AirbnbReservation.identified.where("ends_on >= ? OR changed_at IS NOT NULL", Date.current)
      .order(:starts_on, :id)
    @total = stays.count
    @pages = [ @total.ceildiv(PAGE_SIZE), 1 ].max
    @page = params[:page].to_s.to_i.clamp(1, @pages)
    @reservations = stays.offset((@page - 1) * PAGE_SIZE).limit(PAGE_SIZE)
  end
end
