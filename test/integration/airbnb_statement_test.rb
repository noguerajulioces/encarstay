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

  test "property income opens the monthly breakdown only when an official report exists" do
    AirbnbLedger.create!(starts_on: "2025-01-01", ends_on: "2025-01-01", payments: [ { lines: [
      { date: "2025-01-01", kind: "Reserva", code: "ABC", listing: "Casa", amount: 500, gross: 500, service: 0, cleaning: 0 }
    ] } ])
    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    get admin_income_path
    assert_select "article header h2", "Casa"
    assert_select "a[href*='tab=statement']", count: 0

    AirbnbStatement.import!(StringIO.new(@fields.to_json))
    get admin_income_path
    assert_select "a[href=?]", admin_income_path(tab: "statement", anchor: "mensual"), /Informe mensual de Airbnb/
    assert_select "script[src*='income_chart']", count: 0
  end

  test "monthly charts use the selected report's signed totals and the table's partial months" do
    AirbnbStatement.import!(StringIO.new(@fields.to_json))
    @fields.merge!(starts_on: "2023-12-20", ends_on: "2024-03-14", months: {
      "2024-03" => { gross: 0, total: 0 }, "2024-02" => { gross: 0, total: -722.0 },
      "2024-01" => { gross: 15000, total: 9223.0 }, "2023-12" => { gross: 0, total: -1001 }
    })
    report = AirbnbStatement.import!(StringIO.new(@fields.to_json))
    link = GmailConnection.create!(refresh_token: "sample")
    AirbnbIncomeEvent.create!(gmail_connection: link, kind: "unmatched", received_at: Time.zone.parse("2024-01-01"),
      message_id: "pagado", details: { total: 5050 })
    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    get admin_income_path(tab: "statement", report: report.id)
    assert_response :success
    assert_select "#mensual figure", count: 2
    assert_select "#mensual details[open]" do
      assert_select "summary", "2024 · USD 85,01"
      assert_select "figcaption", /Total Airbnb · 2024/
      assert_select "figure [data-amount]" do |bars|
        assert_equal [ "92,23", "-7,22", "0,00" ], bars.map { |bar| bar["data-amount"] }
        assert_equal [ "Enero", "Febrero", "Marzo · hasta el 14" ], bars.map { |bar| bar["data-month"] }
      end
      assert_select "table tbody tr", count: 3
      assert_select "td[data-label='Avisos Gmail'] a", "50,50"
      assert_select "td[data-label='Total Airbnb'] strong", "-7,22"
      assert_select "td", "Marzo · hasta el 14"
    end
    assert_select "#mensual details:not([open])" do
      assert_select "figure [data-month=?][data-amount=?]", "Diciembre · desde el 20", "-10,01"
      assert_select "figcaption", /USD\s+-10,01/
      assert_select ".income-chart-axis span", "0"
      assert_select ".income-chart-axis span", /\A-\d+/
      assert_select "td", "Diciembre · desde el 20"
    end
  end

  test "a zero balance within one partial month has a readable chart and both dates" do
    row = @fields[:summary].transform_values { 0 }
    @fields.merge!(starts_on: "2025-02-03", summary: row, listings: { "Casa" => row },
      months: { "2025-02" => { gross: 0, total: 0 } }, types: {}, methods_breakdown: [])
    AirbnbStatement.import!(StringIO.new(@fields.to_json))
    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    get admin_income_path(tab: "statement")
    assert_response :success
    assert_select "#mensual figure", /USD\s+0,00/
    assert_select "#mensual figure [data-month=?]", "Febrero · del 3 al 14"
    assert_select "#mensual td", "Febrero · del 3 al 14"
  end
end
