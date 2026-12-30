require "test_helper"
require "support/fake_metrics_http"

class HarnessMetricsTest < ActiveSupport::TestCase
  PLAUSIBLE = "plausible.test"
  GOOGLE = "www.googleapis.com"
  POST = "/blog/verano-en-encarnacion"

  setup do
    @http = FakeMetricsHttp.new
    @env = ENV.to_h.slice("PLAUSIBLE_BACKEND_URL", "PLAUSIBLE_DOMAIN", "GOOGLE_CLIENT_ID", "GOOGLE_CLIENT_SECRET", "APP_HOST")
    ENV.update("PLAUSIBLE_BACKEND_URL" => "http://#{PLAUSIBLE}:8000", "PLAUSIBLE_DOMAIN" => "encarstays.com",
      "GOOGLE_CLIENT_ID" => "client", "GOOGLE_CLIENT_SECRET" => "private-value", "APP_HOST" => "encarstays.com")
  end

  teardown do
    %w[ PLAUSIBLE_BACKEND_URL PLAUSIBLE_DOMAIN GOOGLE_CLIENT_ID GOOGLE_CLIENT_SECRET APP_HOST ].each { |name| ENV[name] = @env[name] }
  end

  test "visits, Airbnb clicks and Google results of a page meet in one row" do
    report = measure { connect_both }

    assert_equal({ "plausible" => "ok", "search_console" => "ok" }, report["sources"])
    page = report["pages"].sole
    assert_equal POST, page["path"]
    assert_equal [ 40, 65, 3 ], page.values_at("visitors", "pageviews", "airbnb_clicks")
    assert_equal [ 900, 4, 11.3 ], page.values_at("impressions", "google_clicks", "position")
    assert_equal [ { "query" => "playas encarnacion", "impressions" => 500, "clicks" => 2, "position" => 9.0 } ], page["queries"]
  end

  test "both sources are asked for 28 days, and Google only for days it has finished counting" do
    travel_to Time.zone.local(2026, 12, 29, 12) do
      measure { connect_both }
    end
    assert_equal [ "28d" ], @http.bodies(PLAUSIBLE).pluck("date_range").uniq
    assert_equal [ %w[ 2026-11-29 2026-12-26 ] ], @http.bodies(GOOGLE).map { |body| body.values_at("startDate", "endDate") }.uniq
  end

  test "private links never leave the app" do
    private_paths = %w[ /review/secret-token /en/review/secret-token /stay/secret-token /bookings/ABC123 /newsletter/confirm/secret-token
      /my-booking /search /blog/a/secret-token /admin ]
    @http.pages = private_paths.map { |path| [ path, 90, 90 ] } + [ [ "/", 9, 9 ], [ "/en/things-to-do/molino", 5, 5 ] ]
    @http.search_pages = [ [ "https://encarstays.com/review/secret-token", 1, 10, 2.0 ], [ "https://otro.example.org/blog/nota", 1, 10, 2.0 ] ]
    @http.search_queries = [ [ "https://encarstays.com/review/secret-token", "secret-query", 1, 10, 2.0 ] ]

    report = measure { connect_both }
    assert_equal [ "/", "/en/things-to-do/molino" ], report["pages"].pluck("path")
    refute_match(/secret|ABC123|otro/, report.to_json)
  end

  test "without the Airbnb goal the clicks are unknown, not zero" do
    @http.pages << [ "/properties", 10, 12 ]
    assert_equal [ 3, 0 ], measure { connect("plausible") }["pages"].pluck("airbnb_clicks")

    @http.define_singleton_method(:plausible) do |query|
      query["filters"].present? ? raise(FakeMetricsHttp::Rejected) : super(query)
    end
    pages = measure["pages"]
    assert_equal [ 40, 10 ], pages.pluck("visitors")
    assert(pages.none? { |page| page.key?("airbnb_clicks") })
  end

  test "one failing source is reported and does not hide the other" do
    measure { connect_both }
    @http.failures = { PLAUSIBLE => :unreachable }
    report = measure
    assert_equal({ "plausible" => "failed", "search_console" => "ok" }, report["sources"])
    assert_equal 900, report["pages"].sole["impressions"]
    assert Harness::MetricSource.find_by!(name: "plausible").failed?

    @http.failures = {}
    measure
    refute Harness::MetricSource.find_by!(name: "plausible").failed?
  end

  test "nothing connected means no numbers and no requests" do
    report = measure
    assert_equal({ "plausible" => "missing", "search_console" => "missing" }, report["sources"])
    assert_empty report["pages"]
    assert_empty @http.requests
  end

  test "the same page under two addresses adds up and weighs its position" do
    @http.search_pages = [ [ "https://encarstays.com#{POST}", 4, 300, 10.0 ], [ "https://www.encarstays.com#{POST}/", 1, 100, 2.0 ] ]
    page = measure { connect("search_console") }["pages"].sole
    assert_equal [ 400, 5, 8.0 ], page.values_at("impressions", "google_clicks", "position")
  end

  test "a page keeps its most seen searches, even the ones nobody opened" do
    address = "https://encarstays.com#{POST}"
    @http.search_queries = 6.times.map { |i| [ address, "abierta #{i}", 9 - i, 10, 3.0 ] } + [ [ address, "vista y no abierta", 0, 800, 12.0 ] ]
    queries = measure { connect("search_console") }["pages"].sole["queries"]
    assert_equal 5, queries.size
    assert_equal "vista y no abierta", queries.first["query"]
  end

  test "a source is only saved once it answers, and its secret stays encrypted" do
    @http.failures = { PLAUSIBLE => [ 401, { error: "private-detail" } ] }
    error = assert_raises(Harness::Metrics::Error) { measure { connect("plausible") } }
    assert_match(/clave/, error.message)
    refute_includes error.message, "private-detail"
    assert_empty Harness::MetricSource.all

    assert_raises(Harness::Metrics::Error) { measure { connect("plausible", "two\nlines") } }

    @http.failures = {}
    measure { connect("plausible") }
    source = Harness::MetricSource.sole
    refute_includes source.attributes.to_json, "stats-key"
    refute_includes source.inspect, source.encrypted_secret
    refute_includes source.to_json, source.encrypted_secret
    assert_equal "Bearer stats-key", @http.requests.last[:headers]["Authorization"]
  end

  test "Search Console picks the verified property of this site" do
    @http.sites = [ { siteUrl: "https://otro.example.org/", permissionLevel: "siteOwner" },
      { siteUrl: "sc-domain:encarstays.com", permissionLevel: "siteUnverifiedUser" },
      { siteUrl: "https://encarstays.com/", permissionLevel: "siteFullUser" } ]
    measure { connect("search_console") }
    assert_equal "https://encarstays.com/", Harness::MetricSource.sole.property
    assert_includes @http.requests.last[:path], "/sites/https%3A%2F%2Fencarstays.com%2F/searchAnalytics/query"

    @http.sites = []
    error = assert_raises(Harness::Metrics::Error) { measure { connect("search_console") } }
    assert_match(/encarstays\.com/, error.message)
  end

  test "a Google project without the API explains what to turn on" do
    @http.failures = { "/webmasters/v3/sites" => [ 403, { error: { errors: [ { reason: "accessNotConfigured" } ] } } ] }
    error = assert_raises(Harness::Metrics::Error) { measure { connect("search_console") } }
    assert_match(/Google Cloud/, error.message)
  end

  private
    def measure
      stub_const(Net, :HTTP, @http) do
        yield if block_given?
        Harness::Metrics.new.to_h
      end
    end

    def connect(name, secret = { "plausible" => "stats-key", "search_console" => "renew" }.fetch(name))
      Harness::MetricSource.connect!(name, secret:)
    end

    def connect_both
      connect("plausible")
      connect("search_console")
    end
end
