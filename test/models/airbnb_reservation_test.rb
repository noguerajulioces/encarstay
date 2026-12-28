require "test_helper"

class AirbnbReservationTest < ActiveSupport::TestCase
  setup do
    @source = calendar_sources(:lago_airbnb)
    @source.update!(ical_url: "https://www.airbnb.com/calendar/ical/4521.ics?s=private")
    @source.update!(last_synced_at: Time.current, last_status: "ok")
    @event = @source.external_events.create!(starts_on: Date.tomorrow, ends_on: Date.current + 4, uid: "abc", summary: "Reserved")
    @code = "HM1234ABCD"
    @mail = GmailConnection.create!(refresh_token: "fake-token", synced_at: Time.current)
  end

  test "matches only the same listing and stay and does not duplicate occupancy" do
    assert_no_difference [ "Booking.count", "ExternalEvent.count" ] do
      2.times { receive(:confirmed, at: 2.minutes.ago) }
    end
    assert_equal 1, AirbnbReservation.count
    assert_equal "Lucía", @event.airbnb_reservation.first_name
    @source.update!(ical_url: "https://www.airbnb.com/calendar/ical/9999.ics")
    assert_nil @event.airbnb_reservation
  end

  test "a new booking cannot borrow a stale calendar entry for the same dates" do
    receive(:confirmed, at: 15.minutes.ago)
    @source.update!(last_synced_at: 9.minutes.ago)
    receive(:cancelled, at: 5.minutes.ago)
    receive(:confirmed, code: "HMREBOOK12", at: 1.minute.ago)
    assert_nil @event.airbnb_reservation
    @source.update!(last_synced_at: Time.current)
    assert_equal "HMREBOOK12", @event.airbnb_reservation.code
  end

  test "tentative and legacy cancelled events never provide a name, even with a matching code" do
    receive(:confirmed, at: 15.minutes.ago)
    %w[ TENTATIVE CANCELLED ].each do |status|
      @event.update!(raw_payload: "STATUS:#{status}\r\nDESCRIPTION:https://www.airbnb.com/hosting/reservations/details/#{@code}")
      assert_nil @event.airbnb_reservation
    end
  end

  test "a new URL or a reactivated feed must sync before providing names" do
    receive(:confirmed, at: 15.minutes.ago)
    assert_predicate @source, :current_for_display?
    @source.update!(active: false)
    @source.update!(active: true)
    assert_nil @event.airbnb_reservation
    @source.update!(last_synced_at: Time.current, last_status: "ok")
    @source.update!(ical_url: "https://www.airbnb.com/calendar/ical/8888.ics")
    refute_predicate @source, :current_for_display?
  end

  test "unavailable nights, duplicate dates and conflicting codes cannot identify a guest" do
    receive(:confirmed)
    @event.update!(summary: "Airbnb (Not available)")
    assert_nil @event.airbnb_reservation
    @event.update!(summary: "Reserved", raw_payload: "DESCRIPTION:https://www.airbnb.com/hosting/reservations/details/HMOTHER123")
    assert_nil @event.airbnb_reservation
    @event.update!(raw_payload: nil)
    receive(:confirmed, code: "HMOTHER123")
    assert_nil @event.airbnb_reservation
    @event.update!(raw_payload: "DESCRIPTION:https://www.airbnb.com/hosting/reservations/details/HM12\r\n 34ABCD")
    assert_equal @code, @event.airbnb_reservation.code
  end

  test "a change without dates requires a newly synced calendar and exact code" do
    receive(:confirmed, at: 1.hour.ago)
    receive(:updated)
    assert_nil @event.airbnb_reservation
    @event.update!(raw_payload: "DESCRIPTION:https://www.airbnb.com/hosting/reservations/details/#{@code}", ends_on: Date.current + 5)
    assert_nil @event.airbnb_reservation
    @source.update!(last_synced_at: Time.current)
    assert_equal "Lucía", @event.airbnb_reservation.first_name
    receive(:cancelled, at: 1.minute.from_now)
    assert_nil @event.airbnb_reservation
  end

  test "a cancellation seen before the original confirmation stays cancelled on retry" do
    receive(:cancelled)
    receive(:confirmed, at: 1.day.ago)
    assert_nil @event.airbnb_reservation
    assert_nil AirbnbReservation.sole.first_name
  end

  test "an update received before the original preserves the name but suppresses an unsafe match" do
    receive(:updated)
    receive(:confirmed, at: 1.hour.ago)
    assert_equal "Lucía", AirbnbReservation.sole.first_name
    assert_nil @event.airbnb_reservation
  end

  test "missing or stale sources and duplicate listings suppress the greeting" do
    receive(:confirmed)
    @mail.update!(synced_at: 1.hour.ago)
    assert_nil @event.airbnb_reservation
    @mail.update!(synced_at: Time.current)
    @source.update!(last_status: "error")
    assert_nil @event.airbnb_reservation
    @source.update!(last_status: "ok")
    properties(:bosque).calendar_sources.create!(name: "Airbnb", ical_url: @source.ical_url)
    assert_nil @event.airbnb_reservation
  end

  test "tokenized feeds need a property listing plus a matching confirmation code, never just dates" do
    receive(:confirmed, at: 5.minutes.ago)
    @source.update!(ical_url: "https://www.airbnb.com.py/calendar/ical/t/#{'ab' * 16}.ics")
    @source.update!(last_synced_at: Time.current, last_status: "ok")
    assert_nil @source.airbnb_id
    @source.property.update!(airbnb_public_url: "https://www.airbnb.com.py/rooms/4521?param=test")
    assert_equal "4521", @source.airbnb_id
    assert_nil @event.airbnb_reservation
    @event.update!(raw_payload: "DESCRIPTION:Reservation URL: https://www.airbnb.com/hosting/reservations/details/#{@code}")
    assert_equal "Lucía", @event.airbnb_reservation.first_name
    @source.property.update!(airbnb_public_url: nil, airbnb_listing_url: "https://www.airbnb.com.py/multicalendar/4521")
    assert_equal "4521", @source.airbnb_id
    @source.property.update!(airbnb_public_url: "https://www.airbnb.com/rooms/12345")
    assert_nil @source.airbnb_id
    assert_nil @event.airbnb_reservation
  end

  private
    def receive(kind, code: @code, at: Time.current)
      data = { kind: kind, code: code }
      if kind == :confirmed
        data.merge!(listing_id: "4521", first_name: "Lucía", starts_on: Date.tomorrow, ends_on: Date.current + 4,
          arrival_time: "14:00", departure_time: "10:00")
      end
      AirbnbReservation.receive(AirbnbNotice.new(**data.reverse_merge(AirbnbNotice.members.index_with(nil))), at: at)
    end
end
