require "test_helper"

class AdminAirbnbPreviewTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Time.zone.local(2027, 2, 12, 16)
    @mail = Mail.new
    @mail.charset = "UTF-8"
    @mail.from = "Airbnb <automated@airbnb.com>"
    @mail["Authentication-Results"] = "mx.google.com; dkim=pass header.i=@automated.airbnb.com"
    @mail.subject = "Reservación confirmada - Noemí Pérez llega el 12 de feb."
    @mail.body = <<~BODY
      [https://www.airbnb.com.py/rooms/4532]
      CASA DEL LAGO
      Llegada Salida vie, 12 de febrero de 2027 dom, 14 de febrero de 2027
      3:00 p. m. 11:30 a. m. Huéspedes 2 adultos
      Código de confirmación HMA1B2C3D4
      https://www.airbnb.com/hosting/reservations/details/HMA1B2C3D4
    BODY
  end

  teardown { AirbnbPreview.clear if defined?(AirbnbPreview) }

  test "a local admin can inspect one original confirmation without changing any bookings or TV" do
    assert_no_difference [ "AirbnbReservation.count", "Booking.count", "ExternalEvent.count", "Screen.count", "GmailConnection.count" ] do
      AirbnbPreview.prepare!(gmail_payload)
      get "/admin/airbnb_preview"
      assert_redirected_to new_admin_session_path
      login
      get "/admin/airbnb_preview"
      assert_response :success
      assert_includes response.headers["Cache-Control"], "no-store"
      assert_includes response.body, "¡Hola, Noemí!"
      assert_includes response.body, "Casa del lago"
      assert_includes response.body, "12/02/2027 · 15:00"
      assert_includes response.body, "14/02/2027 · 11:30"
      %w[ Pérez HMA1B2C3D4 Huéspedes ].each { |secret| refute_includes response.body, secret }
    end
  end

  test "the preview rejects an unverified message and can be erased or allowed to expire" do
    login
    AirbnbPreview.prepare!(gmail_payload)
    delete "/admin/airbnb_preview"
    assert_redirected_to admin_integrations_path
    get "/admin/airbnb_preview"
    refute_includes response.body, "Noemí"
    AirbnbPreview.prepare!(gmail_payload)
    travel 6.hours + 1.second
    get "/admin/airbnb_preview"
    refute_includes response.body, "Noemí"
    @mail.from = "attacker@example.org"
    assert_raises(AirbnbPreview::Invalid) { AirbnbPreview.prepare!(gmail_payload) }
  end

  test "a private TV preview uses the selected sample guide only after the calendar matches" do
    trial = AirbnbPreview.prepare!(gmail_payload)
    login
    path = "/admin/airbnb_preview/tv?guide=casa-del-lago"
    get path
    assert_response :not_found
    AirbnbPreview.save(trial.with(result: "matched", checked_at: "16:00"))
    assert_no_difference [ "Booking.count", "Screen.count", "ExternalEvent.count" ] do
      get path
      assert_response :success
      assert_includes response.headers["Cache-Control"], "no-store"
      assert_select "h1 [data-private]", text: "¡Hola, Noemí!"
      assert_select "a.scan[href=?]", stay_path(token: properties(:lago).guide_token)
      assert_select "meta[http-equiv='refresh']"
      assert_includes response.body, "11:30"
      refute_includes response.body, "HMA1B2C3D4"
      refute_includes response.body, "Pérez"
    end
    travel 6.hours + 1.second
    get path
    assert_response :not_found
  end

  test "a matched listing uses its own cover and restricts the preview to the right guide" do
    trial = AirbnbPreview.prepare!(gmail_payload)
    AirbnbPreview.save(trial.with(result: "matched", checked_at: "16:00"))
    home = properties(:bosque)
    home.update!(airbnb_public_url: "https://www.airbnb.com/rooms/4532")
    home.airbnb_cover.attach(io: StringIO.new(Vips::Image.black(960, 540).jpegsave_buffer),
      filename: "portada-tv.jpg", content_type: "image/jpeg", identify: false,
      metadata: { "listing_id" => "4532", "picture" => "/im/pictures/test.jpeg" })
    login
    get admin_airbnb_preview_path
    assert_response :success
    assert_select "img[src*='portada-tv.jpg']"
    assert_select "select[name=guide] option", count: 1
    assert_select "select[name=guide] option[value=?]", home.slug
    get tv_admin_airbnb_preview_path(guide: properties(:lago).slug)
    assert_response :not_found
    get tv_admin_airbnb_preview_path(guide: home.slug)
    assert_response :success
    assert_select "img.scene-bg[src*='portada-tv.jpg']"
    assert_select "a.scan[href=?]", stay_path(token: home.guide_token)
    home.update!(airbnb_public_url: "https://www.airbnb.com/rooms/999")
    get tv_admin_airbnb_preview_path(guide: home.slug)
    assert_response :not_found
  end

  test "a one-off check rejects the wrong property and keeps the private link off screen" do
    AirbnbPreview.prepare!(gmail_payload)
    login
    post "/admin/airbnb_preview", params: { ical_url: "https://www.airbnb.com/calendar/ical/999.ics?s=link-secret" }
    assert_response :unprocessable_entity
    assert_includes response.body, "otro anuncio"
    refute_includes response.body, "link-secret"
    get "/admin/airbnb_preview"
    assert_includes response.body, "otro anuncio"
    refute_includes response.body, "link-secret"
  end

  test "one-off iCal verification requires a unique, current event and leaves the existing calendars alone" do
    trial = AirbnbPreview.prepare!(gmail_payload)
    url = "https://www.airbnb.com.py/calendar/ical/4532.ics?s=private&locale=es"
    assert_equal :invalid, trial.check_calendar("https://www.airbnb.com.other.example/calendar/ical/4532.ics?s=private")
    assert_equal :invalid, trial.check_calendar("http://www.airbnb.com/calendar/ical/4532.ics?s=private")
    ical = <<~ICAL
      BEGIN:VCALENDAR
      VERSION:2.0
      PRODID:-//Test//ES
      BEGIN:VEVENT
      UID:one
      DTSTART;VALUE=DATE:20270212
      DTEND;VALUE=DATE:20270214
      SUMMARY:Reserved
      DESCRIPTION:Reservation URL: https://www.airbnb.com/hosting/reservations/details/HMA1B2C3D4
      END:VEVENT
      END:VCALENDAR
    ICAL
    http = Object.new
    http.define_singleton_method(:start) do |host, port, **options, &block|
      raise unless host == "www.airbnb.com.py" && port == 443 && options[:use_ssl]
      block.call(self)
    end
    body = ical
    http.define_singleton_method(:get) do |path|
      raise unless [ "/calendar/ical/4532.ics?s=private&locale=es", "/calendar/ical/t/#{'ab' * 16}.ics" ].include?(path)
      Struct.new(:code, :body).new("200", body)
    end
    assert_no_difference [ "CalendarSource.count", "Booking.count", "ExternalEvent.count" ] do
      assert_equal :matched, trial.check_calendar(url, http:)
      opaque = "https://www.airbnb.com.py/calendar/ical/t/#{'ab' * 16}.ics"
      assert_equal :matched, trial.check_calendar(opaque, http:)
      assert_equal "matched", AirbnbPreview.current.result
      body = ical.sub("HMA1B2C3D4", "HMOTHER123")
      assert_equal :mismatch, trial.check_calendar(url, http:)
      body = ical.sub("20270214", "20270215")
      assert_equal :mismatch, trial.check_calendar(url, http:)
      body = ical.sub("SUMMARY:Reserved", "SUMMARY:Reserved\nSTATUS:CANCELLED")
      assert_equal :mismatch, trial.check_calendar(url, http:)
      body = ical.sub("SUMMARY:Reserved", "SUMMARY:Reserved\nSTATUS:TENTATIVE")
      assert_equal :mismatch, trial.check_calendar(url, http:)
      body = ical.sub(/^DESCRIPTION:.+$/, "")
      assert_equal :dates_only, trial.check_calendar(url, http:)
      assert_equal :dates_only, trial.check_calendar(opaque, http:)
      body = ical.sub("END:VCALENDAR", ical[/BEGIN:VEVENT.*END:VEVENT/m].sub("UID:one", "UID:two") + "\nEND:VCALENDAR")
      assert_equal :mismatch, trial.check_calendar(url, http:)
      body = "invalid"
      assert_equal :unavailable, trial.check_calendar(url, http:)
    end
  end

  private
    def gmail_payload
      { "raw" => Base64.urlsafe_encode64(@mail.encoded), "internalDate" => (Time.current.to_i * 1000).to_s }
    end

    def login
      post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    end
end
