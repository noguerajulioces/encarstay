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
end
