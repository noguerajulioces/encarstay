class Admin::ReservationsController < Admin::BaseController
  def index
    register = AirbnbReservationRegister.new
    rows = register.stays
    @listings = (rows.map(&:listing) | register.homes.keys).sort
    @years = rows.filter_map { |stay| stay.arrival&.year&.to_s }.uniq.sort.reverse
    @listing = params[:listing].presence_in(@listings)
    @home = register.homes[@listing]
    @period = params[:period].presence_in(@years + [ "next" ])
    @state = params[:state].presence_in(AirbnbReservationRegister::STATES.keys.map(&:to_s))
    @query = params[:q].to_s.strip.first(100)
    @filters = { listing: @listing, period: @period, state: @state, q: @query.presence }.compact
    rows = rows.select { |row| row.listing == @listing } if @listing
    rows = rows.select { |row| row.state.to_s == @state } if @state
    if @query.present?
      query = @query.downcase
      rows = rows.select { |row| row.code.downcase.include?(query) || row.guest.to_s.downcase.include?(query) }
    end
    if @period == "next"
      rows = register.upcoming(rows)
    else
      rows = rows.select { |row| row.arrival&.year.to_s == @period } if @period
      rows = rows.sort_by { |row| [ row.arrival || Date.new(1), row.code ] }.reverse
    end
    @rows = rows
    @pages = [ rows.size.ceildiv(10), 1 ].max
    @page = params[:page].to_s.to_i.clamp(1, @pages)
    @offset = (@page - 1) * 10
    @items = rows.slice(@offset, 10)
  end
end
