require "test_helper"

class AdminReservationsTest < ActionDispatch::IntegrationTest
  setup do
    @home = properties(:lago)
    @home.update!(airbnb_public_url: "https://www.airbnb.com/rooms/123")
    @gmail = GmailConnection.create!(refresh_token: "test")
    @arrival = Date.current + 4
    @code = "HM12345678"
    AirbnbReservation.create!(code: @code, first_name: "María", listing_id: "123", starts_on: @arrival, ends_on: @arrival + 3)
    AirbnbIncomeEvent.create!(gmail_connection: @gmail, message_id: "one", kind: "confirmed", received_at: Time.current,
      details: { code: @code, listing_id: "123", starts_on: @arrival, ends_on: @arrival + 3, net: 15000 })
  end

  test "protected register, guest search and upcoming property view" do
    get admin_reservations_path
    assert_redirected_to new_admin_session_path
    login
    get admin_reservations_path(q: "maría", listing: @home.name, state: "expected", period: "next")
    assert_response :success
    assert_includes response.headers["Cache-Control"], "no-store"
    assert_select "tbody tr", count: 1
    assert_select "td button strong", "María"
    assert_select "td a[href=?][target=_blank]", "https://www.airbnb.com/hosting/reservations/details/#{@code}"
    assert_select "dialog", /150,00/
    get admin_property_path(@home)
    assert_select "tbody tr", /María/
    assert_select "a[href=?]", admin_reservations_path(listing: @home.name)
    get admin_reservations_path(q: "nobody")
    assert_select "tbody tr", count: 0
  end

  test "remove one filter without dropping an escaped search or keeping unknown params" do
    login
    query = '<b>"María" & Ana</b>'
    get admin_reservations_path(q: "  #{query} ", listing: @home.name, state: "expected", period: "next", other: "unknown")
    assert_select ".stay-empty", "No hay reservas para estos filtros."
    assert_select '[role=group][aria-label="Filtros activos"]' do
      assert_select "a", count: 4
      assert_select "b", count: 0
      assert_select "a[href=?]", admin_reservations_path(listing: @home.name, state: "expected", period: "next"), text: "Búsqueda · #{query}"
      assert_select "a[href=?]", admin_reservations_path(q: query, state: "expected", period: "next"), text: "Propiedad · Casa del Lago"
      assert_select "a[href=?]", admin_reservations_path(q: query, listing: @home.name, period: "next"), text: "Estado · Prevista"
      assert_select "a[href=?]", admin_reservations_path(q: query, listing: @home.name, state: "expected"), text: "Llegada · En curso y próximas"
    end
    get css_select('[aria-label="Filtros activos"] a').find { |link| link.text.include?("Búsqueda") }["href"]
    assert_select "td button strong", "María"
  end

  test "unknown filters and blank searches stay out of the toolbar" do
    login
    get admin_reservations_path(q: "   ", listing: "Otra", period: "last", state: "pending")
    assert_select "td button strong", "María"
    assert_select '[aria-label="Filtros activos"]', count: 0
    get admin_reservations_path(period: @arrival.year, state: "pending")
    assert_select '[aria-label="Filtros activos"] a[href=?]', admin_reservations_path, text: "Llegada · #{@arrival.year}", count: 1
  end

  test "same code combines installments and excludes cohost lines after listing rename" do
    lines = [ [ "Reserva", 2000 ], [ "Reserva", 4000 ], [ AirbnbLedger::COHOST, -1500 ] ].map do |kind, amount|
      { code: @code, listing: "Nombre anterior", kind:, amount:, date: Date.current.iso8601,
        check_in: @arrival.strftime("%m/%d/%Y"), check_out: (@arrival + 3).strftime("%m/%d/%Y") }
    end
    AirbnbLedger.create!(starts_on: Date.current, ends_on: Date.current, payments: [ { lines: } ])
    login
    get admin_reservations_path(q: @code)
    assert_select "tbody tr", count: 1
    assert_select "td.stay-title", "Nombre anterior"
    assert_select "td.amount", "60,00"
    assert_select "td.amount", "90,00"
    assert_select ".stay-line", count: 2
    get admin_property_path(@home)
    assert_select "tbody tr", /Parcial/
  end

  test "pagination and cancelled names" do
    11.times do |i|
      AirbnbReservation.create!(code: "HM0000000#{i}", first_name: "Private", listing_id: "123",
        starts_on: @arrival, ends_on: @arrival + 2, cancelled_at: Time.current)
    end
    login
    get admin_reservations_path(state: "cancelled")
    assert_select "tbody tr", count: 10
    refute_includes response.body, "Private"
    assert_select "a[href=?]", admin_reservations_path(state: "cancelled", page: 2)
    get admin_reservations_path(state: "cancelled", listing: @home.name, page: 2)
    assert_select "tbody tr", count: 1
    assert_select "a[href=?]", admin_reservations_path(state: "cancelled", listing: @home.name, page: 1), text: "← Anterior"
    assert_select '[aria-label="Filtros activos"] a[href=?]', admin_reservations_path(state: "cancelled"), text: "Propiedad · Casa del Lago"
  end

  private
    def login
      post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    end
end
