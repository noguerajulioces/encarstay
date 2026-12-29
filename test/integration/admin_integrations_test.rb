require "test_helper"

class AdminIntegrationsTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  test "only admins see the integration and oauth requires an unexpired state" do
    get admin_integrations_path
    assert_redirected_to new_admin_session_path
    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    get admin_integrations_path
    assert_response :success
    assert_select "h1", "Airbnb y Gmail"
    refute_includes response.body, "tok-lago-fixture"
    get admin_gmail_callback_path, params: { state: "bad", code: "fake" }
    assert_redirected_to admin_integrations_path
    assert_nil GmailConnection.first
  end

  test "admins can request a sync and disconnect locally" do
    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    GmailConnection.create!(refresh_token: "secret-token")
    get admin_integrations_path
    assert_response :success
    refute_includes response.body, "secret-token"
    assert_enqueued_with(job: SyncAirbnbEmailsJob) { post admin_gmail_sync_path }
    delete admin_gmail_path
    assert_redirected_to admin_integrations_path
    assert_empty GmailConnection.all
  end

  test "an opaque calendar keeps its private address out of the panel and indicates how to pair it" do
    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    source = calendar_sources(:lago_airbnb)
    source.update!(ical_url: "https://www.airbnb.com.py/calendar/ical/t/#{'ab' * 16}.ics")
    get admin_property_path(source.property)
    refute_includes response.body, source.ical_url
    get admin_integrations_path
    assert_includes response.body, "URL pública"
    source.property.update!(airbnb_listing_url: "https://www.airbnb.com.py/multicalendar/8888")
    get admin_integrations_path
    assert_includes response.body, "Anuncio 8888"
    refute_includes response.body, source.ical_url
  end
  test "confirmed stays paginate in a frame with safe host links and original dates" do
    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    get admin_integrations_path
    assert_select "turbo-frame#confirmations", /Todavía no hay/
    11.times do |i|
      AirbnbReservation.create!(code: "HM123456%02d" % i, first_name: "Ana", listing_id: "123",
        starts_on: Date.current, ends_on: Date.tomorrow, changed_at: (Time.current if i.zero?))
    end
    get admin_integrations_path
    assert_select "turbo-frame#confirmations tbody tr", count: 10
    assert_select "tbody tr:first-child", /Cambio comunicado/
    assert_select 'a[href="https://www.airbnb.com/hosting/reservations/details/HM12345600"][target="_blank"]'
    assert_select "a[href=?]", admin_integrations_path(page: 2), text: "Siguiente"

    get admin_integrations_path(page: 2), headers: { "Turbo-Frame" => "confirmations" }
    assert_select "turbo-frame#confirmations tbody tr", count: 1
    assert_select "tbody a", /HM12345610/
    assert_select "nav a", text: "Anterior"
    assert_select "#confirmations nav a", text: "Siguiente", count: 0
    assert_nil AirbnbReservation.new(code: "../invalid").host_url
  end
end
