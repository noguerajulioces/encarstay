require "test_helper"

class AirbnbLedgerTest < ActionDispatch::IntegrationTest
  def export
    <<~CSV
      Fecha,Tipo,Código de confirmación,Anuncio,Moneda,Monto,Cobrado,Tarifa de limpieza,Tarifa por servicio,Tarifa por mascotas,Impuestos liquidados por Airbnb,Ingresos brutos,Año de ingresos,Huésped
      12/30/2025,Payout,,,USD,,80.01,,,,,,,
      12/30/2025,Reserva,ABC,Casa,USD,100.01,,"10,50",5,0,0,105.01,2025,Privado
      12/30/2025,Cobro como coanfitrión,ABC,Casa,USD,-20,,,,,,,2025,
      12/29/2025,Payout,,,USD,,9,,,,,,,
      12/29/2025,Reserva,ABC,Casa,USD,10,,,,,,,2025,
      12/29/2025,Ajuste de la resolución,ABC,Casa,USD,-1,,,,,,,2025,
    CSV
  end

  test "repeated imports preserve split reservations without counting transfers twice" do
    2.times { AirbnbLedger.import!(StringIO.new(export)) }
    ledger = AirbnbLedger.sole
    assert_equal 8901, ledger.paid
    assert_equal 10901, ledger.combined
    assert_equal 1050, ledger.lines.first["cleaning"]
    refute_includes ledger.payments.to_json, "Privado"
    assert_raises(ArgumentError) { AirbnbLedger.import!(StringIO.new(export.sub("80.01", "80.02"))) }
    assert_raises(ArgumentError) { AirbnbLedger.import!(StringIO.new(export.sub("USD", "EUR"))) }
    assert_equal 8901, ledger.reload.paid
    get admin_income_path(tab: "ledger")
    assert_redirected_to new_admin_session_path
    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    get admin_income_path(tab: "ledger", year: "2025", listing: "Casa")
    assert_response :success
    assert_includes response.headers["Cache-Control"], "no-store"
    assert_select "tfoot a", "109,01"
    assert_select "#movimientos tbody tr", count: 4
  end
end
