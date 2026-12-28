class PropertiesController < ApplicationController
  def index
    @search = Search.new(search_params)

    @comparison = Property.includes(:amenities).order(:capacity, :name).for_guests.map do |property|
      { property: property, amenity_keys: property.amenities.map(&:key) }
    end
  end

  def show
    @property = Property.active.with_attached_photos.find_by!(slug: params[:slug])
    return redirect_to properties_path, status: :see_other unless @property.airbnb_url
    @search = Search.new(params.permit(:check_in, :check_out, :guests))
    @reviews = @property.reviews.approved.recent
    @nearby_guide = @property.guide_entries.published.limit(4)
    @nearby_guide = GuideEntry.attractions.published.featured.ordered.limit(4) if @nearby_guide.empty?

    if @property.coordinates?
      @attraction_distances =
        GuideEntry.attractions.published
          .where.not(latitude: nil, longitude: nil)
          .map { |entry| [ entry, @property.distance_km_to(entry.latitude, entry.longitude) ] }
          .sort_by(&:last)
          .first(5)
    end
  end

  private
    def search_params
      params.fetch(:search, {}).permit(:check_in, :check_out, :guests)
    end
end
