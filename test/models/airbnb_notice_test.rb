require "test_helper"

class AirbnbNoticeTest < ActiveSupport::TestCase
  DETAILS = "https://www.airbnb.com.py/hosting/reservations/details/HMABCD1234?tab=overview"
  ROOM = "https://www.airbnb.com.py/rooms/1234567890123456789"
  SUBJECT = "Reservación confirmada - Lucía Duarte llega el 23 ene."
  BODY = <<~MAIL
    ¡NUEVA RESERVACIÓN CONFIRMADA! LUCÍA LLEGA EL 23 ENE.
    #{DETAILS}
    Mensaje de la huésped
    Enviar un mensaje a Lucía [#{DETAILS}]
    #{ROOM}?foo=1
    CASA BRISA Casa/depto. entero [#{ROOM}]
    Llegada
    Salida
    sáb, 23 de ene de 2027
    lun, 25 de ene de 2027
    2:00 p.m. 10:00 a.m.
    HUÉSPEDES 2 adultos CÓDIGO DE CONFIRMACIÓN HMABCD1234 EL HUÉSPED PAGÓ
  MAIL

  def test_confirmed_notice_has_only_necessary_fields_in_local_time
    assert_equal({
      kind: :confirmed, code: "HMABCD1234", listing_id: "1234567890123456789",
      first_name: "Lucía", starts_on: Date.new(2027, 1, 23), ends_on: Date.new(2027, 1, 25),
      arrival_time: "14:00", departure_time: "10:00"
    }, parse.to_h)
  end

  def test_viajeros_identifies_the_same_schedule_without_relaxing_confirmation_checks
    alternate = BODY.sub("HUÉSPEDES", "VIAJEROS")
    assert_equal parse, parse(SUBJECT, alternate)
    assert_equal parse, parse(SUBJECT, alternate.sub("VIAJEROS", "Viajeros"))
    assert_nil parse(SUBJECT, alternate.sub("VIAJEROS", "VIAJEROSADICIONALES"))
    assert_nil parse(SUBJECT, alternate.sub("CONFIRMACIÓN HMABCD1234", "CONFIRMACIÓN HMZZZZ1234"))
    assert_nil parse(SUBJECT, alternate.sub("Mensaje", "#{ROOM}99 Mensaje"))
    assert_nil parse(SUBJECT.sub("23", "24"), alternate)
  end

  def test_yearless_dates_use_local_receipt_date_and_can_cross_new_year
    body = BODY.sub("sáb, 23 de ene de 2027", "dom 27 de dic")
      .sub("lun, 25 de ene de 2027", "vie 1 de ene")
      .sub("2:00 p.m. 10:00 a.m.", "12:00 p. m. 12:00 a. m.")
      .sub("CONFIRMACIÓN HMABCD1234", "CONFIRMACIÓN [one-time ...]")
    notice = parse(SUBJECT.sub("23 ene", "27 dic"), body)
    assert_equal Date.new(2026, 12, 27), notice.starts_on
    assert_equal Date.new(2027, 1, 1), notice.ends_on
    assert_equal "12:00", notice.arrival_time
    assert_equal "00:00", notice.departure_time
    assert_equal "HMABCD1234", notice.code
  end

  def test_changes_and_cancellations_are_bound_to_the_correct_code
    update = parse("Reservación actualizada", "HEMOS ACTUALIZADO TU RESERVACIÓN CON LUCÍA #{DETAILS}")
    assert_equal({ kind: :updated, code: "HMABCD1234" }, update.to_h.compact)
    cancel = parse("Cancelada: reservación HMABCD1234 del 5–7 de ene", "")
    assert_equal({ kind: :cancelled, code: "HMABCD1234" }, cancel.to_h.compact)
    assert_nil parse("Lucía quiere hacer un cambio en su reservación")
    assert_nil parse("Reservación actualizada", "Aviso sin enlace")
  end

  def test_ambiguous_or_untrusted_data_is_skipped
    assert_nil parse(SUBJECT, BODY.sub("Mensaje", "#{ROOM}99 Mensaje"))
    assert_nil parse(SUBJECT, BODY.sub("Mensaje", DETAILS.sub("HMABCD1234", "HMZZZZ1234")))
    assert_nil parse(SUBJECT, BODY.sub("CONFIRMACIÓN HMABCD1234", "CONFIRMACIÓN HMZZZZ1234"))
    assert_nil parse(SUBJECT, BODY.gsub(ROOM, "https://evil.example/rooms/123"))
    assert_nil parse(SUBJECT, BODY.gsub(ROOM, "https://evil.example/?redirect=#{ROOM}"))
    assert_nil parse(SUBJECT, BODY.sub("Mensaje", "Llegada Salida sáb, 23 de ene de 2027"))
    assert_nil parse(SUBJECT.sub("Lucía", "<script>"))
  end

  def test_invalid_or_inconsistent_dates_and_times_are_skipped
    assert_nil parse(SUBJECT.sub("23", "25"))
    assert_nil parse(SUBJECT, BODY.sub("25 de ene", "31 de feb"))
    assert_nil parse(SUBJECT, BODY.sub("25 de ene", "25 de eneroooo"))
    assert_nil parse(SUBJECT, BODY.sub("25 de ene de 2027", "21 de ene"))
    assert_nil parse(SUBJECT, BODY.sub("25 de ene", "21 de ene"))
    assert_nil parse(SUBJECT, BODY.sub("10:00", "10:99"))
    assert_nil parse(SUBJECT, BODY.sub("2:00", "22:00"))
    assert_nil parse(SUBJECT, "")
  end

  def test_24_hour_schedule
    assert_equal "14:00", parse(SUBJECT, BODY.sub("2:00 p.m.", "14:00")).arrival_time
    assert_nil parse(SUBJECT, BODY.sub("2:00 p.m.", "25:00"))
  end

  def test_ambiguous_yearless_stays_that_already_ended_are_ignored
    body = BODY.sub("23 de ene de 2027", "16 de dic").sub("25 de ene de 2027", "18 de dic")
    assert_nil parse(SUBJECT.sub("23 ene", "16 dic"), body)
  end

  private
    def parse(subject = SUBJECT, body = BODY)
      AirbnbNotice.parse(subject: subject, body: body, received_at: Time.new(2026, 12, 20, 9, 0, 0, "-03:00"))
    end
end
