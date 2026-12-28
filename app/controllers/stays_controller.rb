class StaysController < ApplicationController
  layout "stay"

  def show
    no_store
    response.headers["Referrer-Policy"] = "no-referrer"
    response.headers["X-Robots-Tag"] = "noindex, nofollow"
    @property = Property.active.find_by!(guide_token: params[:token])
    @sections = @property.stay_sections.published.ordered
    places = @property.guide_entries.published
    @recommendations = places.attractions.or(places.events.upcoming.unscope(:order))
      .order("property_recommendations.position", :title_es).with_attached_cover_image
    @contact = Setting.current.whatsapp_number.presence || ENV["WHATSAPP_NUMBER"]
  end
end
