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
end
