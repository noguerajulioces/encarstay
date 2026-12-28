class HomeController < ApplicationController
  def index
    # Mismo orden que el comparador (capacidad ascendente) para que la vitrina
    # y /properties cuenten la misma historia.
    @properties = Property.order(:capacity, :name).for_guests
    @categories = Category.ordered
  end
end
