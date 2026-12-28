class BookingsController < ApplicationController
  before_action :protect_redirect

  def new
    property = Property.active.find_by(slug: params[:property_slug].to_s)
    continue_to_airbnb(property, params.permit(:check_in, :check_out, :guests))
  end

  # A cached form may still submit. Use a GET on the destination and discard
  # all personal data. There is no local booking or notification.
  def create
    details = params.expect(booking: [ :property_id, :check_in, :check_out, :guests_count ])
    property = Property.active.find_by(id: details[:property_id])
    continue_to_airbnb(property, details.slice(:check_in, :check_out).merge(guests: details[:guests_count]))
  end

  def show
    redirect_to "https://www.airbnb.com/trips", allow_other_host: true, status: :see_other
  end

  private
    def protect_redirect
      no_store
      response.headers["Referrer-Policy"] = "no-referrer"
    end

    def continue_to_airbnb(property, attributes)
      destination = property&.airbnb_url(Search.new(attributes))
      redirect_to destination || properties_path, allow_other_host: true, status: :see_other
    end
end
