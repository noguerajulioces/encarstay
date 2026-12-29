require "test_helper"

class PublicBookingFlowTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @property = properties(:lago)
    @check_in = Date.current + 30
    @check_out = @check_in + 3
  end

  test "home offers only active Airbnb stays in every language, without direct sales or chat" do
    @property.update!(airbnb_public_url: "https://www.airbnb.com/hosting/listings/editor/4521/")
    [ nil, "pt", "en" ].each do |locale|
      get root_path(locale: locale)
      assert_response :success
      assert_select "h1", /Encarnación/i
      assert_select "#alojamientos a[href='https://www.airbnb.com.py/rooms/4521'][rel~='noopener']"
      assert_select 'a.airbnb-button[data-navigation-property-param=?][data-navigation-source-param="home/index"]', @property.slug
      assert_select "#alojamientos a[href=?]", property_path(@property, locale: locale)
      assert_select "a[href*='my-booking'], form[action*='bookings'], form[action*='subscription']", count: 0
      assert_select "a[href='https://www.airbnb.com/trips']"
      refute_includes response.body, properties(:bosque).name
      refute_match(/wa\.me|whatsapp|direct bookings|reservas directas|reservas diretas|sin comisiones|sem intermediários|hosting\/listings/i, response.body)
    end
  end

  test "search leads to the listing with the same dates and party size" do
    @property.update!(airbnb_public_url: "https://www.airbnb.com.py/rooms/4521")
    get search_path(search: { check_in: @check_in, check_out: @check_out, guests: 2 })
    follow_redirect!
    assert_response :success
    assert_match @property.name, response.body
    assert_select "#comparador a[href=?]", "https://www.airbnb.com.py/rooms/4521?check_in=#{@check_in}&check_out=#{@check_out}&adults=2"
    assert_select 'a.airbnb-button[data-navigation-property-param=?][data-navigation-source-param="properties/index"]', @property.slug
  end

  test "the listing links to Airbnb without showing a local price, deposit or calendar" do
    @property.update!(airbnb_public_url: "https://www.airbnb.com/rooms/4521?share_id=discard")
    [ nil, "pt", "en" ].each do |locale|
      get property_path(@property, locale: locale, check_in: @check_in, check_out: @check_out, guests: 3)
      assert_response :success
      assert_select "h1", @property.name
      assert_select "a[href=?]", "https://www.airbnb.com.py/rooms/4521?check_in=#{@check_in}&check_out=#{@check_out}&adults=3"
      assert_select 'a.airbnb-button[data-navigation-property-param=?][data-navigation-source-param="properties/show"]', @property.slug
      assert_select "turbo-frame#quote, [data-controller='date-range'], a[href*='/bookings'], form[action*='/bookings']", count: 0
      refute_match(/wa\.me|whatsapp|share_id|schema.org\/InStock|priceCurrency|Gs\.|[sS]eña|deposit|sin intermediarios/i, response.body)
    end
  end

  test "old checkout links continue on the right Airbnb listing with just dates and party size" do
    @property.update!(airbnb_public_url: "https://www.airbnb.com.py/rooms/4521?source_impression_id=secret")
    %w[es pt en].each do |locale|
      get new_booking_path(locale: locale == "es" ? nil : locale, property_slug: @property.slug,
        check_in: @check_in, check_out: @check_out, guests: 2, email: "guest@example.test")
      assert_response :see_other
      assert_equal "no-referrer", response.headers["Referrer-Policy"]
      assert_equal "https://www.airbnb.com.py/rooms/4521?check_in=#{@check_in}&check_out=#{@check_out}&adults=2", response.location
    end
  end

  test "a stale checkout form cannot save a reservation, send email or forward personal details" do
    @property.update!(airbnb_public_url: "https://www.airbnb.com/hosting/listings/editor/4521/")
    assert_no_enqueued_emails do
      assert_no_difference "Booking.count" do
        post bookings_path, params: { booking: { property_id: @property.id, check_in: @check_in,
          check_out: @check_out, guests_count: 3, guest_name: "Ana", guest_email: "guest@example.test",
          guest_phone: "01234567", notes: "private" } }
      end
    end
    assert_response :see_other
    assert_equal "https://www.airbnb.com.py/rooms/4521?check_in=#{@check_in}&check_out=#{@check_out}&adults=3", response.location
    assert_equal "no-referrer", response.headers["Referrer-Policy"]
  end

  test "old lookups do not expose a guest, a code or a confirmation form" do
    booking = @property.book!(check_in: @check_in, check_out: @check_out, guests_count: 2,
      guest_name: "Adriana", guest_email: "guest@example.test")
    [ booking_path(booking.code), booking_path("UNKNOWN"), booking_lookup_path ].each do |url|
      get url
      assert_response :see_other
      assert_equal "https://www.airbnb.com/trips", response.location
      assert_equal "no-referrer", response.headers["Referrer-Policy"]
      refute_includes response.body, booking.code
    end
  end

  test "city guides and the private manual never offer WhatsApp or a local reservation" do
    @property.update!(airbnb_public_url: "https://www.airbnb.com/rooms/4521")
    Setting.current.update!(whatsapp_number: "595981111111")
    event = GuideEntry.create!(kind: "event", title_es: "Encuentro en la costanera", published: true,
      starts_at: @check_in.noon, external_url: "https://wa.me/12345")
    get event_path(event)
    assert_response :success
    assert_select "a[href=?]", "https://www.airbnb.com.py/rooms/4521?check_in=#{@check_in}&check_out=#{@check_in + 1}"
    refute_match(/whatsapp|wa\.me|595981111111|reservá directo|\/bookings/i, response.body)
    [ nil, "pt", "en" ].each do |locale|
      get stay_path(token: @property.guide_token, locale: locale)
      assert_response :success
      assert_select "a[href='https://www.airbnb.com/trips'][rel~='noreferrer']"
      refute_match(/whatsapp|wa\.me|595981111111|\/bookings/i, response.body)
    end
  end

  test "mismatched, missing or inactive listings never get a booking link from the catalog or a legacy form" do
    @property.update!(airbnb_public_url: "https://www.airbnb.com/rooms/4101")
    source = calendar_sources(:lago_airbnb)
    source.update!(ical_url: "https://www.airbnb.com/calendar/ical/7102.ics?s=private-token")
    get properties_path
    assert_select "a[href*='/rooms/']", count: 0
    refute_match(/private-token|calendar\/ical/, response.body)
    get property_path(@property)
    assert_redirected_to properties_path
    get new_booking_path(property_slug: @property.slug)
    assert_redirected_to properties_path
    source.update!(active: false)
    get new_booking_path(property_slug: @property.slug, guests: 99, check_in: Date.yesterday, check_out: Date.tomorrow)
    assert_equal "https://www.airbnb.com.py/rooms/4101", response.location
    @property.update!(active: false)
    post bookings_path, params: { booking: { property_id: @property.id, guests_count: 2 } }
    assert_redirected_to properties_path
    get new_booking_path(property_slug: properties(:bosque).slug)
    assert_redirected_to properties_path
  end
end
