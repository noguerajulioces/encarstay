require "test_helper"
require "support/harness_provider"
require "support/fake_metrics_http"

class HarnessMetricsFlowTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include HarnessProvider

  ENVIRONMENT = { "PLAUSIBLE_BACKEND_URL" => "http://plausible.test:8000", "PLAUSIBLE_DOMAIN" => "encarstays.com",
    "GOOGLE_CLIENT_ID" => "client", "GOOGLE_CLIENT_SECRET" => "private-value", "APP_HOST" => "encarstays.com" }.freeze

  setup do
    @fake = FakeMetricsHttp.new
    @env = ENVIRONMENT.keys.to_h { |name| [ name, ENV[name] ] }
    ENV.update(ENVIRONMENT)
  end

  teardown { ENV.update(@env) }

  test "only administrators can connect or disconnect a source" do
    connect_plausible
    get new_harness_plausible_path
    assert_redirected_to new_admin_session_path
    post harness_plausible_path, params: { api_key: "other" }
    assert_redirected_to new_admin_session_path
    post harness_search_console_path
    assert_redirected_to new_admin_session_path
    get harness_search_console_callback_path(state: "x", code: "y")
    assert_redirected_to new_admin_session_path
    assert_no_difference("Harness::MetricSource.count") { delete harness_plausible_path }
  end

  test "a Plausible key is checked, saved and never shown again" do
    sign_in
    get harness_credentials_path
    assert_select "a[href=?]", new_harness_plausible_path, text: "Conectar"

    @fake.failures = { "plausible.test" => [ 401, {} ] }
    offline { post harness_plausible_path, params: { api_key: "stats-key" } }
    assert_response :unprocessable_entity
    assert_select "[role=alert]", /clave/
    refute_includes response.body, "stats-key"

    @fake.failures = {}
    offline { post harness_plausible_path, params: { api_key: "stats-key" } }
    assert_redirected_to harness_credentials_path(anchor: "mediciones")
    follow_redirect!
    assert_select ".settings-row", /Plausible.*encarstays\.com/m
    refute_includes response.body, "stats-key"

    delete harness_plausible_path
    assert_empty Harness::MetricSource.all
  end

  test "Search Console asks Google for read access and requires the same browser to come back" do
    sign_in
    get harness_search_console_callback_path(state: "bad", code: "fake")
    assert_redirected_to harness_credentials_path(anchor: "mediciones")
    assert_empty Harness::MetricSource.all

    post harness_search_console_path
    consent = URI.decode_www_form(URI(response.location).query).to_h
    assert_equal "https://www.googleapis.com/auth/webmasters.readonly", consent["scope"]
    assert_equal harness_search_console_callback_url, consent["redirect_uri"]

    offline { get harness_search_console_callback_path(state: consent["state"], code: "once") }
    assert_redirected_to harness_credentials_path(anchor: "mediciones")
    assert_equal "sc-domain:encarstays.com", Harness::MetricSource.sole.property

    offline { get harness_search_console_callback_path(state: consent["state"], code: "once") }
    assert_equal "No se autorizó la conexión. Volvé a intentarlo.", flash[:alert]
  end

  test "sources that this server cannot reach say what is missing" do
    ENV.update("PLAUSIBLE_BACKEND_URL" => nil, "GOOGLE_CLIENT_ID" => nil)
    skip "Google credentials live in the encrypted file" if Harness::SearchConsole::Authorization.new.configured?
    sign_in
    get harness_credentials_path
    assert_select "a[href=?]", new_harness_plausible_path, count: 0
    assert_select "form[action=?]", harness_search_console_path, count: 0
    assert_select ".settings-row small", text: /servidor/, count: 2
  end

  test "an SEO answer keeps the numbers it was given and shows them" do
    connect_plausible
    @fake.pages << [ "/review/secret-token", 90, 90 ]
    sign_in
    turn = ask_seo
    assert_equal 40, turn.metrics["pages"].sole["visitors"]

    get harness_conversation_path(turn.conversation)
    assert_select ".reply-metrics summary", /Mediciones/
    assert_select ".reply-metrics tbody tr", count: 1
    assert_select ".reply-metrics th", text: "/blog/verano-en-encarnacion"
    assert_select ".source-note", /Search Console/
    refute_includes response.body, "secret-token"
  end

  test "an SEO answer without sources says so and offers to connect them" do
    sign_in
    turn = ask_seo
    get harness_conversation_path(turn.conversation)
    assert_select ".reply-metrics", count: 0
    assert_select ".source-note a[href=?]", harness_credentials_path(anchor: "mediciones")
  end

  test "a source that stops answering is flagged and the request still completes" do
    connect_plausible
    @fake.failures = { "plausible.test" => :unreachable }
    sign_in
    assert ask_seo.completed?
    get harness_credentials_path
    assert_select ".settings-row .row-alert", /última lectura/
  end

  private
    def offline(&)
      stub_const(Net, :HTTP, @fake, &)
    end

    def connect_plausible
      offline { Harness::MetricSource.connect!("plausible", secret: "stats-key") }
    end

    def sign_in
      post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    end

    def ask_seo
      credential = Harness::Credential.create!(provider: "anthropic", name: "Equipo", api_key: "test-only")
      conversation = users(:admin).harness_conversations.create!(title: "SEO")
      turn = conversation.turns.create!(user: users(:admin), prompt: "Revisá el sitio", request_id: SecureRandom.uuid, role: "seo",
        bot_key: "seo", bot_name: "SEO y GEO", credential:, credential_version: credential.lock_version, model_id: "claude-sonnet-5-6")
      respond_with({ answer: "La nota de verano es la más leída." })
      offline { Harness::ReplyJob.perform_now(turn.id) }
      turn.reload
    end
end
