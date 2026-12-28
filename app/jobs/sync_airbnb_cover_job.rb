class SyncAirbnbCoverJob < ApplicationJob
  queue_as :default

  def perform(property_id = nil)
    if property_id
      property = Property.find_by(id: property_id)
      AirbnbCover.new(property).refresh if property
    else
      Property.active.includes(:calendar_sources).find_each(&:sync_airbnb_cover_later)
    end
  end
end
