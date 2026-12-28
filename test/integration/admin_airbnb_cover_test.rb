require "test_helper"

class AdminAirbnbCoverTest < ActionDispatch::IntegrationTest
  setup do
    @home = properties(:lago)
    @path = "/admin/properties/#{@home.slug}/airbnb_cover"
  end

  test "preview and refresh require an administrator" do
    get @path
    assert_redirected_to new_admin_session_path
    post @path
    assert_redirected_to new_admin_session_path
  end

  test "the editor offers automatic mode and a sample TV with no stay or device" do
    login
    get edit_admin_property_path(@home)
    assert_response :success
    assert_select "#welcome input[type=radio][value=''][checked]"
    assert_select "#welcome a[href=?]", @path
    assert_select "#welcome a[href='#property_airbnb_public_url']"
    assert_no_difference [ "Screen.count", "Booking.count", "AirbnbReservation.count" ] do
      get @path
      assert_response :success
      assert_includes response.headers["Cache-Control"], "no-store"
      assert_select "h1 [data-private]", text: "¡Hola, Valentina!"
      assert_select "a.scan[href=?]", stay_path(token: @home.guide_token)
      assert_select "script", count: 0
      assert_select "img.scene-bg", count: 0
    end
    post @path
    assert_redirected_to admin_property_path(@home, anchor: "tv")
  end

  test "the admin thumbnail, preview and live TV use the same local file with no listing data" do
    @home.update!(airbnb_public_url: "https://www.airbnb.com/rooms/4532", welcome_locale: "pt")
    @home.airbnb_cover.attach(io: StringIO.new(Vips::Image.black(1920, 1080).jpegsave_buffer),
      filename: "portada-tv.jpg", content_type: "image/jpeg", identify: false,
      metadata: { "listing_id" => "4532", "picture" => "/im/pictures/test.jpeg" })
    login
    get edit_admin_property_path(@home)
    assert_select "#welcome img[alt='Portada de Airbnb']"
    get admin_property_path(@home)
    assert_select "form[action=?][method='post']", @path
    get @path
    assert_response :success
    assert_select "html[lang='pt']"
    assert_select "a.scan[href=?]", stay_path(token: @home.guide_token, locale: "pt")
    assert_select "img.scene-bg", count: 1
    background = css_select("img.scene-bg").first["src"]
    assert_match %r{/rails/active_storage/}, background
    refute_match(/muscache|airbnb\.com|test\.jpeg/, response.body)
    get tv_path
    Screen.pair!(code: Screen.sole.pairing_code, property: @home, label: "Sala")
    get tv_path
    assert_select "img.scene-bg", count: 1
    assert_equal URI(background).path, URI(css_select("img.scene-bg").first["src"]).path
    refute_includes response.body, "Valentina"
    get background
    follow_redirect! if response.redirect?
    assert_response :success
    assert_equal "image/jpeg", response.media_type
  end

  private
    def login
      post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    end
end
