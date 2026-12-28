require "test_helper"

class WelcomeTest < ActiveSupport::TestCase
  setup do
    @property = properties(:lago)
    @day = Date.new(2027, 1, 24)
    @source = calendar_sources(:lago_airbnb)
    @source.update!(ical_url: "https://www.airbnb.com/calendar/ical/4521.ics")
    @source.update!(last_synced_at: Time.current, last_status: "ok")
    GmailConnection.create!(refresh_token: "test", synced_at: Time.current)
  end

  test "only a confirmed stay greets by first name, from the configured lead to checkout in local time" do
    reservation = book(status: :pending, locale: "pt")
    assert_neutral welcome
    reservation.confirm!
    assert_neutral welcome("12:29")
    greeting = welcome("12:30")
    assert_equal "Ana", greeting.first_name
    assert_equal "pt", greeting.locale
    assert_equal :direct, greeting.source
    assert_equal Time.zone.local(2027, 1, 26, 10), greeting.departure
    refute_nil greeting.identity
    assert_equal greeting.identity, welcome("09:59", @day + 2).identity
    assert_neutral welcome("10:00", @day + 2)
    reservation.cancel!
    assert_neutral welcome
  end

  test "local midnight bounds the lead and a UTC clock still follows Paraguay dates" do
    @property.update!(arrival_time: "00:30", welcome_lead_minutes: 90)
    book(source: :manual)
    assert_neutral Welcome.for(@property, now: Time.utc(2027, 1, 24, 2, 59))
    assert_equal :manual, Welcome.for(@property, now: Time.utc(2027, 1, 24, 3)).source
    @property.update!(welcome_lead_minutes: 0)
    assert_neutral welcome("00:29")
    assert_equal "Ana", welcome("00:30").first_name
  end

  test "a late checkout cannot reveal the incoming guest and corrections cannot follow another stay" do
    @property.update!(departure_time: "13:00")
    book(check_in: @day - 2, check_out: @day)
    book(guest_name: "João Silva")
    old = welcome("12:29")
    assert_equal "Ana", old.first_name
    assert_neutral welcome("12:30")
    incoming = welcome("13:00")
    assert_equal "João", incoming.first_name
    refute_equal old.identity, incoming.identity
  end

  test "reloading a screen drops its cached greeting if the calendar lost the stay" do
    travel_to @day.in_time_zone.change(hour: 17)
    @source.update!(last_synced_at: Time.current)
    GmailConnection.sole.update!(synced_at: Time.current)
    event = calendar_event
    airbnb
    screen = Screen.pair!(code: Screen.issue!.first.pairing_code, property: @property, label: "Sala")
    assert_equal "Lúcia", screen.welcome.first_name
    event.destroy!
    assert_nil screen.reload.welcome.first_name
  end

  test "Airbnb greeting uses the reservation hours, current event dates and property locale" do
    @property.update!(welcome_locale: "pt")
    event = calendar_event
    assert_neutral welcome
    reservation = airbnb
    assert_neutral welcome("14:29")
    greeting = welcome("14:30")
    assert_equal "Lúcia", greeting.first_name
    assert_equal :airbnb, greeting.source
    assert_equal "pt", greeting.locale
    assert_equal Time.zone.local(2027, 1, 26, 11, 30), greeting.departure
    assert_neutral welcome("11:30", @day + 2)

    reservation.update!(changed_at: 5.minutes.ago)
    event.update!(ends_on: @day + 3, raw_payload: "DESCRIPTION:https://www.airbnb.com/hosting/reservations/details/HM1234ABCD")
    assert_equal Time.zone.local(2027, 1, 27, 11, 30), welcome.departure
    refute_equal greeting.identity, welcome.identity
    reservation.update!(cancelled_at: Time.current)
    assert_neutral welcome
  end

  test "a mirrored block does not hide a direct stay but unknown or conflicting guests do" do
    booking = book
    event = calendar_event(summary: "Airbnb (Not available)")
    assert_equal "Ana", welcome.first_name
    event.update!(summary: "Reserved")
    assert_neutral welcome
    airbnb
    assert_neutral welcome
    booking.cancel!
    assert_equal "Lúcia", welcome.first_name
    calendar_event(uid: "another")
    assert_neutral welcome
  end

  test "other properties, maintenance and inactive properties never identify a guest" do
    book
    assert_neutral Welcome.for(properties(:bosque), now: @day.in_time_zone.change(hour: 16))
    @property.blocks.create!(starts_on: @day, ends_on: @day + 1, reason: "Mantenimiento")
    assert_neutral welcome
    @property.update!(active: false)
    assert_neutral welcome("18:00", @day + 1)
  end

  test "never render an email as a first name or more than 32 characters" do
    stay = book(guest_name: "private@example.com")
    assert_neutral welcome
    [ "––", "12345", "<script>", "..." ].each do |invalid|
      stay.update!(guest_name: invalid)
      assert_neutral welcome
    end
    stay.update!(guest_name: "Ángela Gómez")
    assert_equal "Ángela", welcome.first_name
    stay.update!(guest_name: "A" * 40)
    assert_equal "A" * 32, welcome.first_name
  end

  private
    def book(**attrs)
      @property.book!({ check_in: @day, check_out: @day + 2, guest_name: " Ana María López ", guest_email: "sample@example.com",
        guests_count: 1, status: :confirmed }.merge(attrs))
    end

    def calendar_event(**attrs)
      @source.external_events.create!({ starts_on: @day, ends_on: @day + 2, summary: "Reserved", uid: "event" }.merge(attrs))
    end

    def airbnb
      AirbnbReservation.create!(listing_id: "4521", code: "HM1234ABCD", starts_on: @day, ends_on: @day + 2,
        first_name: "Lúcia", arrival_time: "16:00", departure_time: "11:30", confirmed_at: 1.day.ago)
    end

    def welcome(clock = "16:00", date = @day)
      Welcome.for(@property, now: Time.zone.parse("#{date} #{clock}"))
    end

    def assert_neutral(greeting)
      assert_equal :neutral, greeting.source
      assert_nil greeting.first_name
      assert_nil greeting.departure
      assert_nil greeting.identity
    end
end
