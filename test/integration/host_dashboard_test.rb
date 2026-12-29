require "test_helper"

class HostDashboardTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Time.zone.local(2027, 1, 30, 9)
    @home = properties(:lago)
    @source = calendar_sources(:lago_airbnb)
    @source.update!(ical_url: "https://www.airbnb.com.py/calendar/ical/4101.ics?s=private-token")
    @source.update!(last_synced_at: Time.current, last_status: "ok")
    @gmail = GmailConnection.create!(refresh_token: "not-shown", synced_at: Time.current)
    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
  end

  test "the dashboard distinguishes a delayed calendar from a missing one or an empty week" do
    @source.update!(last_synced_at: 2.hours.ago)
    get admin_root_path
    assert_select "#agenda h3", "Calendarios pendientes de actualización"
    assert_select "#agenda a[href=?]", admin_integrations_path, "Revisar conexiones"

    @source.update!(last_synced_at: Time.current)
    get admin_root_path
    assert_select "#agenda h3", "Sin llegadas ni salidas esta semana"

    @source.update!(active: false)
    get admin_root_path
    assert_select "#agenda h3", "Conectá tu calendario de Airbnb"
  end

  test "the host sees the next seven days of Airbnb arrivals and checkouts with matched names only" do
    today = Date.current
    @source.external_events.create!(uid: "departing", starts_on: today - 4, ends_on: today, summary: "Reserved")
    @source.external_events.create!(uid: "arriving", starts_on: today, ends_on: today + 3, summary: "Reserved")
    @source.external_events.create!(uid: "busy", starts_on: today + 3, ends_on: today + 6, summary: "Airbnb (Not available)")
    AirbnbReservation.create!(code: "HMTEST1234", first_name: "Mariela", listing_id: "4101",
      starts_on: today, ends_on: today + 3, arrival_time: "15:30", departure_time: "11:15", confirmed_at: 4.hours.ago)
    properties(:bosque).book!(guest_name: "Invitado anterior", guest_email: "old@example.test", guests_count: 1,
      check_in: today + 2, check_out: today + 4).confirm!
    get admin_root_path
    assert_response :success
    assert_includes response.headers["Cache-Control"], "no-store"
    assert_select "#agenda [data-movement='arrival']", count: 1, text: /Mariela/
    assert_select "#agenda [data-movement='departure']", count: 2
    assert_select "#agenda", /15:30/
    assert_select "#agenda", /11:15/
    assert_equal "departure", css_select("#agenda [data-movement]").first["data-movement"]
    refute_match(/Invitado anterior|HMTEST1234|private-token|not-shown|Pendientes de confirmar|WhatsApp/, response.body)
    [ admin_calendar_path, admin_properties_path, admin_screens_path, admin_integrations_path,
      admin_property_stay_sections_path(@home), admin_property_airbnb_cover_path(@home) ].each do |path|
      assert_select "a[href=?]", path
    end

    @gmail.update!(synced_at: 30.minutes.ago)
    get admin_root_path
    assert_select "#agenda [data-movement='arrival']", count: 1
    refute_includes response.body, "Mariela"
    @source.update!(active: false)
    get admin_root_path
    assert_select "#agenda [data-movement]", count: 0
  end

  test "the host calendar separates Airbnb nights, unavailable dates, and maintenance across month boundaries" do
    today = Date.current
    @source.external_events.create!(uid: "across", starts_on: today, ends_on: today + 4, summary: "Reserved")
    @source.external_events.create!(uid: "busy", starts_on: today + 4, ends_on: today + 7, summary: "Airbnb (Not available)")
    @home.blocks.create!(starts_on: today + 7, ends_on: today + 8, reason: "Pintura")
    @home.book!(guest_name: "Histórico", guest_email: "old@example.test", guests_count: 1,
      check_in: today + 9, check_out: today + 12).confirm!

    get admin_calendar_path(month: "2027-02")
    assert_response :success
    assert_select "tr[data-property=?]", @home.slug do
      assert_select "td", count: 28
      assert_select "td[data-night='stay']", count: 2
      assert_select "td[data-night='blocked']", count: 3
      assert_select "td[data-night='maintenance']", count: 1
      assert_select "td[data-date='2027-02-08'][data-night='empty']"
    end
    assert_select "[data-movement='departure']", count: 1
    assert_select "[data-movement='arrival']", count: 0
    refute_match(/Histórico|Directa|Nueva reserva|private-token|Airbnb \(Not available\)/, response.body)
    get admin_calendar_path(month: "2027-01")
    assert_select "td[data-night='stay']", count: 2
    assert_select "[data-movement='arrival']", count: 1
    @source.update!(active: false)
    get admin_calendar_path(month: "2027-01")
    assert_select "td[data-night='stay']", count: 0
    assert_select "tr[data-property=?] td[data-night='unknown']", @home.slug, count: 31
  end

  test "missing or stale calendars cannot make empty numbers look like confirmed occupancy" do
    @source.external_events.create!(uid: "old", starts_on: Date.current, ends_on: Date.tomorrow, summary: "Reserved")
    @source.update!(last_synced_at: 2.hours.ago)
    get admin_root_path
    assert_select ".host-today dd", text: "—", count: 3
    assert_select "#agenda [data-movement='arrival']", text: /Revisar sincronización/
    get admin_integrations_path
    assert_select "a[href=?]", admin_property_path(@home, anchor: "calendarios")
    @source.update!(last_synced_at: Time.current)
    get admin_root_path
    assert_equal %w[1 0 1], css_select(".host-today dd").map(&:text)
    @source.update!(active: false)
    get admin_root_path
    assert_select ".host-today dd", text: "—", count: 3
  end

  test "same-day turnovers show the cleaning window only for a fresh, unambiguous pair in the same home" do
    @source.external_events.create!(uid: "one", starts_on: Date.yesterday, ends_on: Date.current, summary: "Reserved")
    @source.external_events.create!(uid: "two", starts_on: Date.current, ends_on: Date.tomorrow, summary: "Reserved")
    AirbnbReservation.create!(code: "HMTEST2234", first_name: "Andrea", listing_id: "4101",
      starts_on: Date.current, ends_on: Date.tomorrow, arrival_time: "15:30", confirmed_at: 2.hours.ago)
    get admin_root_path
    assert_select "#turnovers li", count: 1, text: /10:00 – 15:30/
    assert_select "#turnovers", /#{@home.name}/
    refute_includes css_select("#turnovers").text, "Andrea"
    @home.update!(departure_time: "16:00")
    get admin_root_path
    assert_select "#turnovers", /Revisar horarios/
    @source.update!(last_status: "error")
    get admin_root_path
    assert_select "#turnovers", count: 0
  end
end
