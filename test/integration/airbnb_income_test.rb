require "test_helper"

class AirbnbIncomeTest < ActionDispatch::IntegrationTest
  class Mailbox
    attr_reader :queries
    def initialize(*pages)
      @pages = pages
      @queries = []
    end

    def page(**query)
      @queries << query
      result = @pages.shift
      raise result if result.is_a?(Exception)
      AirbnbMailbox::Page.new(result, @pages.any? ? "next" : nil)
    end
  end

  setup do
    @gmail = GmailConnection.create!(refresh_token: "test", synced_at: Time.current)
    @home = properties(:lago)
    @home.update!(airbnb_public_url: "https://www.airbnb.com/rooms/123", income_owner: "Mamá")
    @confirm = AirbnbMailbox::Message.new("Reservación confirmada - Ana llega el 27 dic.", <<~BODY, Time.zone.local(2026, 12, 5))
      Private text https://www.airbnb.com.py/rooms/123
      Llegada Salida dom, 27 de dic de 2026 mié, 30 de dic de 2026 2:00 p.m. 11:00 a.m.
      VIAJEROS 2 adultos CÓDIGO DE CONFIRMACIÓN HM12345678
      EL HUÉSPED PAGÓ $58.40 x 3 noches $175.20 Tarifa de limpieza $20.00
      TOTAL (USD) $195.20 PAGO AL ANFITRIÓN Tarifa de la habitación por 3 noches $219.00
      Tarifa de limpieza $20.00 Ajuste del precio por noche -$43.80
      Tarifa de servicio para anfitriones (15.5%) -$30.26 Comisión del coanfitrión -$144.94
      GANAS $20.00
    BODY
    @payment = AirbnbMailbox::Message.new("Te enviamos un cobro de $35.00 USD", <<~BODY, Time.zone.local(2026, 12, 28))
      Tu dinero se envió el 28 de diciembre y debería llegarte a más tardar el 4 de enero de 2027.
      Cuenta bancaria checking 1111 ID de cobro M-EXAMPLE1 Detalles
      Ana $164.94 USD Alojamiento • 27/12/2026 - 30/12/2026 Casa (123) HM12345678
      Leo $15.00 USD Alojamiento • 20/12/2026 - 22/12/2026 Depto (456) HM98765432
      Ana -$144.94 USD Cobro del coanfitrión • 27/12/2026 - 30/12/2026 Casa (123) HM12345678
      Total pagado: $35.00 USD
    BODY
    @import = AirbnbIncomeImport.new(@gmail)
  end

  test "history has no lower bound, resumes and reconciles grouped payments once without retaining personal text" do
    first = item("payment", @payment)
    box = Mailbox.new([ first ], [ first, item("copy", @payment), item("confirm", @confirm) ])
    assert @import.advance(mailbox: box)
    assert GmailConnection.fresh?
    assert_nil @gmail.income_synced_at
    assert_nil box.queries.first[:since]
    assert_raises(AirbnbMailbox::TemporaryError) do
      @import.advance(mailbox: Mailbox.new(AirbnbMailbox::TemporaryError.new))
    end
    assert_equal "next", @gmail.reload.income_page_token
    refute @import.advance(mailbox: box)
    assert_equal box.queries.first[:income_before], box.queries.last[:income_before]
    assert_equal "next", box.queries.last[:page_token]
    assert_equal 3, AirbnbIncomeEvent.count
    assert_equal "Ana", AirbnbGuestName.sole.name
    assert_nil @gmail.income_failed_at
    assert_equal 1, report.payouts.size
    assert_equal "2027-01-04", report.payouts.sole["expected_on"]
    assert_equal 3500, report.payouts.sole["total"]
    stay = report.stays.first
    assert_equal "Conciliado", stay.status
    assert_equal 16494, stay.net
    assert_equal 2000, stay.sent
    assert_equal 2000, stay.share("Julio")
    assert_equal 14494, stay.share("Mamá")
    assert_equal(-4380, stay.data["discounts"])
    assert_equal "Sin confirmación", report.stays.last.reason
    refute_match(/Ana|checking|Private text/, AirbnbIncomeEvent.pluck(:details).to_json)
    incremental = Mailbox.new([])
    @import.advance(mailbox: incremental)
    assert incremental.queries.first[:since]
    @gmail.disconnect!
    assert_empty AirbnbIncomeEvent.all
  end

  test "a later cohost deduction reconciles only when the host keeps the exact cleaning fee" do
    original = @confirm.body.sub("Comisión del coanfitrión -$144.94", "").sub("GANAS $20.00", "GANAS $164.94")
    import(@confirm.with(body: original), @payment)
    stay = report.stays.first
    assert stay.cleaning_only_payout?
    assert_equal "Conciliado", stay.status
    assert_equal 2000, stay.share("Julio")
    assert_equal 14494, stay.share("Mamá")
    import(@confirm.with(body: original), @payment.with(body: @payment.body.sub("144.94", "144.95").sub("35.00", "34.99")))
    assert_equal "Diferencia de cobro", report.stays.first.reason
  end

  test "historical commission and short stay cleaning come from the notice, never from defaults" do
    text = @confirm.body.gsub("Tarifa de limpieza $20.00", "Tarifa de limpieza para estancias cortas $4.00")
      .sub("(15.5%) -$30.26", "(3.0%) -$5.38").sub("Comisión del coanfitrión -$144.94", "").sub("GANAS $20.00", "GANAS $173.82")
    import(@confirm.with(body: text))
    stay = report.stays.sole
    assert_equal 400, stay.cleaning
    assert_equal(-538, stay.data["commission"])
    assert_equal 17382, stay.net
    @home.update!(income_owner: "Julio")
    assert_equal 17382, report.stays.sole.share("Julio")
    @home.update!(cleaning_recipient: "Mamá")
    assert_equal 400, report.stays.sole.share("Mamá")
    import(@confirm.with(body: text.gsub("Tarifa de limpieza para estancias cortas $4.00", "")))
    assert_equal "Limpieza sin detallar", report.stays.sole.reason
    assert_equal 0, report.stays.sole.share("Julio")
  end

  test "cancellations, changes, unbalanced payouts and different amounts are not automatically distributed" do
    import(@confirm, @payment.with(body: @payment.body.sub("35.00", "55.00")))
    assert_equal "unmatched", report.issues.sole.kind
    import(@confirm, @payment.with(body: @payment.body.sub("164.94", "165.94").sub("35.00", "36.00")))
    assert_equal "Diferencia de cobro", report.stays.first.reason
    import(@confirm, @payment.with(subject: "Reservación actualizada", body: "https://www.airbnb.com/hosting/reservations/details/HM12345678"))
    assert_equal "Cambio comunicado", report.stays.sole.reason
    import(@confirm, @payment.with(subject: "Cancelada: reservación HM12345678"))
    assert_equal "Cancelada", report.stays.sole.reason
    refute report.stays.sole.allocatable?
  end

  test "old punctuation and mixed settlement with a resolution outside a reservation" do
    old = @confirm.with(subject: "Reservación confirmada - ⁨Ana & Cía.⁩ llega el 27 dic..")
    transfer = @payment.with(subject: "Enviamos un pago de $35.00.", body: <<~BODY)
      Detalles Monto Home 12/27/2026 - 12/30/2026 HM12345678 - Guest - House ID del anuncio: 123 $20.00
      Resolution Payout 12/01/2026 - 12/05/2026 Resolution Payout ID del anuncio: 123 $15.00
      Monto pagado (USD) $35.00
    BODY
    import(old, transfer)
    assert_equal 16494, report.stays.sole.net
    assert_equal 2000, report.stays.sole.sent
    assert_equal 3500, report.payouts.sole["total"]
    assert_equal "resolution", report.payouts.sole["lines"].last["type"]
  end

  test "private report, links, date filters and settings for both beneficiaries" do
    import(@confirm, @payment)
    get admin_income_path
    assert_redirected_to new_admin_session_path
    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    get admin_income_path(period: "2026-12")
    assert_response :success
    assert_includes response.headers["Cache-Control"], "no-store"
    assert_select "tbody tr", /144,94/
    assert_select ".income-person", /20,00/
    get admin_income_path(period: "2025-12")
    assert_select ".income-summary", /0,00/
    Admin::IncomeController::TABS.each_key do |tab|
      get admin_income_path(period: "all", tab: tab)
      assert_response :success
    end
    get admin_income_path(period: "2026", person: "Mamá")
    assert_select ".income-drawer", /144,94/
    get admin_income_path(code: "HM12345678")
    assert_select ".income-drawer", /30,26/
    get admin_income_path(configure: 1)
    assert_select "select[name*='cleaning_recipient']"
    assert_select "input[name*='cleaning_fee']", count: 0
    patch admin_income_path, params: { properties: { @home.id => { income_owner: "Julio", cleaning_recipient: "Mamá", cleaning_fee_cents: 99999 } } }
    assert_response :see_other
    assert_equal "Julio", @home.reload.income_owner
    assert_equal "Mamá", @home.cleaning_recipient
    refute_equal 99999, @home.cleaning_fee_cents
    patch admin_income_path, params: { properties: { @home.id => { income_owner: "Otro", cleaning_recipient: "Mamá" } } }
    assert_equal "Julio", @home.reload.income_owner
  end

  test "income page incorporates imported Gmail notices after the historical CSV exactly once" do
    AirbnbLedger.create!(starts_on: "2026-12-25", ends_on: "2026-12-25", payments: [
      { paid: 100, lines: [ { listing: "Anterior", amount: 100, gross: 100, service: 0, cleaning: 0,
        kind: "Reserva", date: "2026-12-25", code: "OTHER" } ] }
    ])
    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    import(@confirm)
    get admin_income_path(listing: @home.name)
    assert_select ".income-forecast summary", /164,94/
    assert_select "article header strong", "0,00"
    import(@confirm, @payment, @payment)
    get admin_income_path(listing: @home.name)
    assert_select ".income-forecast summary", /0,00/
    assert_select "article header strong", "164,94"
    assert_select ".income-movements p", count: 1
    assert_select ".income-unresolved", /Anuncio sin identificar/
    refute_includes response.body, "checking 1111"
  end

  private
    def report
      AirbnbIncomeReport.new([ @home ])
    end

    def item(id, message)
      AirbnbMailbox::IncomeMessage.new(id, message)
    end

    def import(*messages)
      @import.advance(mailbox: Mailbox.new(messages.each_with_index.map { |message, i| item(i.to_s, message) }))
    end
end
