require "test_helper"

class AirbnbGuestNameTest < ActiveSupport::TestCase
  setup do
    AirbnbLedger.create!(starts_on: Date.yesterday, ends_on: Date.current, payments: [
      { lines: [ { code: "HM12345678", listing: "Casa", date: Date.current.iso8601, kind: "Reserva", amount: 100 } ] }
    ])
  end

  test "backfill only joins known bookings and preserves CSV names across replay, pruning and cancellation" do
    data = "\uFEFFCódigo de confirmación,Huésped,Contacto\nHM12345678,Ana López,private\nHM12345678,Ana López,private\nOTHER123,Otro,private\n"
    2.times { assert_equal 1, AirbnbGuestName.import!(StringIO.new(data)) }
    AirbnbGuestName.remember("HM12345678", "Ana", at: Time.current)
    assert_equal "Ana López", AirbnbGuestName.sole.name
    refute_includes AirbnbGuestName.sole.attributes.values, "private"
    AirbnbReservation.create!(code: "HM12345678", first_name: "Ana", ends_on: 5.days.ago.to_date)
    AirbnbReservation.prune!
    assert_empty AirbnbReservation.all
    assert_equal "Ana López", AirbnbReservationRegister.new.stays.sole.guest
    AirbnbReservation.create!(code: "HM12345678", cancelled_at: Time.current)
    assert_empty AirbnbReservation.identified
    assert_equal "Ana López", AirbnbReservationRegister.new.stays.sole.guest
  end

  test "conflicting names never replace the existing name" do
    AirbnbGuestName.remember("HM12345678", "Ana", at: Time.current)
    data = "Código de confirmación,Huésped\nHM12345678,Otra\nHM12345678,Ana\n"
    assert_raises(ArgumentError) { AirbnbGuestName.import!(StringIO.new(data)) }
    assert_equal "Ana", AirbnbGuestName.sole.name
  end
end
