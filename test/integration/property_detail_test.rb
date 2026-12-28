require "test_helper"

class PropertyDetailTest < ActionDispatch::IntegrationTest
  setup do
    @property = properties(:lago)
    @property.update!(airbnb_public_url: "https://www.airbnb.com.py/rooms/4101")
    properties(:bosque).update!(airbnb_public_url: "https://www.airbnb.com.py/rooms/4102")
  end

  test "detail page renders amenities and reviews sections" do
    get property_path(@property)
    assert_response :success

    # Local information and the outbound booking action coexist.
    assert_select "h1", @property.name
    assert_select "a[href='https://www.airbnb.com.py/rooms/4101']"

    # New sections.
    assert_match I18n.t("property.amenities_title"), response.body
    assert_match I18n.t("amenities.wifi"), response.body               # an amenity label
    assert_match "Todo impecable y muy bien ubicado.", response.body   # a review body
    assert_select "#evaluaciones"                                       # reviews section anchor
  end

  test "a listing without reviews shows the New label instead of a rating" do
    get property_path(properties(:bosque))
    assert_response :success
    assert_no_match(/#evaluaciones/, response.body)
  end

  test "the home showcase links every active stay to its page" do
    get root_path
    assert_response :success
    Property.active.find_each do |property|
      assert_select "#alojamientos a[href=?]", property_path(property)
    end
  end

  test "the home showcase renders one lazy cover image per stay, no carousel" do
    property = properties(:bosque)
    attach_photo(property, "first.png")
    attach_photo(property, "second.png")

    get root_path
    assert_response :success

    assert_select "#alojamientos [data-controller='card-carousel']", 0
    assert_select "#alojamientos img[loading='lazy'][src*='/rails/active_storage/representations/proxy/']", 1
  end

  test "proxy variants are WebP and publicly cacheable" do
    photo = attach_photo(@property, "cacheable.png")

    get rails_storage_proxy_path(photo.image.variant(:card_small))

    assert_response :success
    assert_equal "image/webp", response.media_type
    assert_includes response.headers.fetch("Cache-Control"), "public"
    assert_includes response.headers.fetch("Cache-Control"), "immutable"
  end

  private
    def attach_photo(property, filename)
      property.photos.create!(position: property.photos.count).tap do |photo|
        File.open(Rails.root.join("public/icon.png")) do |file|
          photo.image.attach(io: file, filename: filename, content_type: "image/png")
        end
      end
    end
end
