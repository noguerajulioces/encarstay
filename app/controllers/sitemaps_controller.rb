class SitemapsController < ApplicationController
  def show
    @properties = Property.alphabetically.for_guests
    @events = GuideEntry.events.published.ordered
    @attractions = GuideEntry.attractions.published.ordered
    @posts = Post.published.recent
  end
end
