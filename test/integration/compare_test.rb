require "test_helper"

class CompareTest < ActionDispatch::IntegrationTest
  setup do
    properties(:lago).update!(airbnb_public_url: "https://www.airbnb.com.py/rooms/4101")
    properties(:bosque).update!(airbnb_listing_url: "https://www.airbnb.com/multicalendar/4102")
  end

  test "the comparator lists every active stay without availability chips until dates are picked" do
    get properties_path
    assert_response :success
    assert_select "#comparador article", Property.active.count
    assert_match properties(:lago).name, response.body
    assert_match properties(:bosque).name, response.body
    assert_no_match I18n.t("compare.available"), response.body

    # Distancias por calle: se muestran cuando están cargadas y se omiten si no.
    assert_match I18n.t("compare.distance_center", distance: "1,2 km"), response.body
    assert_match I18n.t("compare.distance_costanera", distance: "2,3 km"), response.body
  end

  test "the catalog passes chosen dates to Airbnb and makes no local availability or price claims" do
    check_in = Date.current + 30
    properties(:lago).blocks.create!(starts_on: check_in, ends_on: check_in + 2)
    get properties_path(search: { check_in: check_in.to_s, check_out: (check_in + 2).to_s, guests: 2 })
    assert_response :success
    [ 4101, 4102 ].each do |id|
      assert_select "#comparador a[href=?]", "https://www.airbnb.com.py/rooms/#{id}?check_in=#{check_in}&check_out=#{check_in + 2}&adults=2"
    end
    assert_select "a[href*='multicalendar'], a[href*='bookings']", count: 0
    refute_match(/Gs\.|US\$|No disponible|Precio total|Disponible para/i, response.body)
  end

  test "a group above a stay's capacity sees its limit instead of an availability verdict" do
    check_in = Date.current + 30
    get properties_path(search: { check_in: check_in.to_s, check_out: (check_in + 2).to_s, guests: 3 })
    assert_response :success
    assert_match I18n.t("compare.fits_up_to", count: properties(:bosque).capacity), response.body
    assert_select "#comparador a[href*='/rooms/4102']", count: 0
    assert_select "#comparador a[href*='/rooms/4101']"
  end
end
