require "test_helper"

class TvWelcomeTest < ActionDispatch::IntegrationTest
  setup do
    @property = properties(:lago)
    @property.update!(wifi_name: "Lago wifi", welcome_locale: "pt")
    @admin = open_session
    @admin.post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    get tv_path
    @screen = Screen.pair!(code: Screen.sole.pairing_code, property: @property, label: "Sala")
    @arrival = Time.zone.local(2027, 2, 19, 14)
    @source = calendar_sources(:lago_airbnb)
    @source.update!(ical_url: "https://www.airbnb.com/calendar/ical/4521.ics")
    @source.update!(last_synced_at: @arrival, last_status: "ok")
    GmailConnection.create!(refresh_token: "sample", synced_at: @arrival)
    @source.external_events.create!(uid: "arrival", starts_on: @arrival.to_date, ends_on: @arrival.to_date + 2, summary: "Reserved")
    @booking = AirbnbReservation.create!(code: "HMTEST1234", listing_id: "4521", first_name: "João",
      starts_on: @arrival.to_date, ends_on: @arrival.to_date + 2, confirmed_at: @arrival - 1.day)
  end

  test "on check-in the TV changes revision, shows only a first name and clears it on checkout" do
    travel_to @arrival - 91.minutes
    get tv_path
    refute_includes response.body, "João"
    get tv_status_path
    old = response.parsed_body["version"]
    travel 1.minute
    get tv_status_path
    refute_equal old, response.parsed_body["version"]
    refute_includes response.body, "João"
    get tv_path
    assert_select "html[lang=pt]"
    assert_select "h1", /João/
    assert_select "[data-private]", minimum: 1
    assert_includes response.body, "Lago wifi"
    %w[ Nascimento joao@example.com ].each { |s| refute_includes response.body, s }
    refute_includes response.body, @booking.code
    assert_includes response.body, "10:00"
    travel_to Time.zone.local(2027, 2, 21, 10)
    get tv_path
    refute_includes response.body, "João"
  end

  test "admin corrections cannot leak across a cancellation or be submitted from an outdated tab" do
    travel_to @arrival
    @admin.get admin_screens_path
    key = @admin.css_select("input[name=welcome_key]").first["value"]
    @admin.patch admin_screen_path(@screen), params: { corrected_name: "Jo", welcome_key: key }
    get tv_path
    assert_select "h1", /Jo!/
    @booking.update!(cancelled_at: Time.current)
    get tv_path
    refute_includes response.body, "Jo!"
    AirbnbReservation.create!(code: "HMTEST5678", listing_id: "4521", first_name: "Emilia",
      starts_on: @arrival.to_date, ends_on: @arrival.to_date + 2, confirmed_at: @arrival - 1.minute)
    @admin.get admin_screens_path
    assert_empty @admin.css_select("input[name=corrected_name]").first["value"].to_s
    @admin.patch admin_screen_path(@screen), params: { corrected_name: "Antiguo", welcome_key: key }
    get tv_path
    assert_select "h1", /Emilia/
    refute_includes response.body, "Antiguo"
    refute_includes response.body, "Jo!"
  end

  test "manual corrections show a single name and can revert to the original" do
    travel_to @arrival
    key = @screen.reload.current_key
    [ "John Other", "other@example.com", "123456", "A" * 33 ].each do |name|
      @admin.patch admin_screen_path(@screen), params: { corrected_name: name, welcome_key: key }
      get tv_path
      assert_select "h1", /João/
      assert_nil @screen.reload.corrected_name
      refute_includes css_select("h1 [data-private]").text, name
    end
    @admin.patch admin_screen_path(@screen), params: { corrected_name: "Jo", welcome_key: key }
    @admin.get admin_screens_path
    assert_equal "Jo", @admin.css_select("input[name=corrected_name]").first["value"]
    @admin.patch admin_screen_path(@screen), params: { corrected_name: "", welcome_key: key }
    get tv_path
    assert_select "h1", /João/
  end

  test "configuring a welcome checks the schedule and escapes messages" do
    @admin.patch admin_property_path(@property), params: { property: { arrival_time: "32:30", welcome_lead_minutes: -1 } }
    assert_equal 422, @admin.response.status
    @admin.patch admin_property_path(@property), params: { property: { arrival_time: "15:00", departure_time: "11:00",
      welcome_lead_minutes: 0, welcome_locale: "pt", welcome_text: "<script>hey()</script>" } }
    assert_equal "15:00", @property.reload.arrival_time
    travel_to @arrival
    get tv_path
    refute_includes response.body, "João"
    travel 1.hour
    GmailConnection.sole.update!(synced_at: Time.current)
    get tv_path
    assert_select "h1", /João/
    assert_includes response.body, "&lt;script&gt;"
    refute_includes response.body, "<script>hey()"
  end
end
