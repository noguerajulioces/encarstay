class Admin::BookingsController < Admin::BaseController
  def index
    @properties = Property.alphabetically
    @bookings = Booking.includes(:property).order(created_at: :desc)
    @bookings = @bookings.where(status: params[:status]) if params[:status].present?
    @bookings = @bookings.where(property_id: params[:property_id]) if params[:property_id].present?
  end

  def show
    @booking = Booking.find(params[:id])
  end
end
