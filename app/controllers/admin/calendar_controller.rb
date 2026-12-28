class Admin::CalendarController < Admin::BaseController
  def show
    @month = parse_date("#{params[:month]}-01")&.beginning_of_month || Date.current.beginning_of_month
    @days = @month..@month.end_of_month
    @properties = Property.active.alphabetically.includes(:calendar_sources).to_a
    @agenda = AirbnbAgenda.new(@properties, @days)
    @nights = @agenda.nights
    @upcoming_blocks = Block.where(ends_on: Date.tomorrow..).order(:starts_on).includes(:property)
  end
end
