require "test_helper"

class AirbnbStatementTest < ActionDispatch::IntegrationTest
  setup do
    row = { gross: 15000, adjustments: -5000, service: -2500, tax: 0, total: 7500 }
    @fields = {
      starts_on: "2025-01-01", ends_on: "2025-02-14", issued_on: "2025-02-14", summary: row,
      listings: { "Casa" => row }, months: { "2025-01" => { gross: 15000, total: 7500 }, "2025-02" => { gross: 0, total: 0 } },
      types: { "Alojamientos" => 12500, "Ajuste relativo a los servicios del anfitrión" => -4500, "Resoluciones" => -500 },
      methods_breakdown: [ { name: "Transferencia", currency: "USD", total: 7500 } ]
    }
  end

  test "independent snapshot, exact arithmetic, protected dashboard, period and idempotency" do
    2.times { AirbnbStatement.import!(StringIO.new(@fields.to_json)) }
    report = AirbnbStatement.sole
    assert_equal 12000, report.combined_estimate
    assert_equal 12500, report.after_service
    link = GmailConnection.create!(refresh_token: "sample")
    [ "2025-01-15", "2025-02-15" ].each do |day|
      AirbnbIncomeEvent.create!(gmail_connection: link, kind: "unmatched", received_at: Time.zone.parse(day), message_id: day, details: { total: 5000 })
    end
    assert_equal({ "2025-01" => 5000 }, report.payouts_by_month)
    get admin_income_path(tab: "statement")
    assert_redirected_to new_admin_session_path
    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    get admin_income_path(tab: "statement")
    assert_response :success
    assert_includes response.headers["Cache-Control"], "no-store"
    assert_select "h1", "Informe de Airbnb"
    assert_select "#anuncios td", "Casa"
    assert_select "#mensual", /Diferencia · USD 25,00/
    assert_select "h2", /Neto conjunto estimado · USD 120,00/
    get admin_income_path(period: "all")
    assert_select ".income-summary", /0,00/
    assert_select "a[href=?]", admin_income_path(tab: "statement")
    link.disconnect!
    assert_equal 1, AirbnbStatement.count
  end

  test "rejects invalid totals or missing months" do
    @fields[:months].delete("2025-02")
    assert_raises(ActiveRecord::RecordInvalid) { AirbnbStatement.import!(StringIO.new(@fields.to_json)) }
    assert_empty AirbnbStatement.all
  end
end
