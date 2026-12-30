class Harness::SearchConsole < Harness::Metrics::Client
  NAME = "Search Console"
  DELAY = 3.days
  QUERIES = 5

  def self.available?
    Authorization.new.configured?
  end

  def self.host
    ENV.fetch("APP_HOST", "encarstays.com")
  end

  def initialize(refresh_token, property = nil, **)
    @refresh_token, @property = refresh_token, property
    super(**)
  end

  def verify_property
    sites = request { |http| http.get("/webmasters/v3/sites", headers) }.fetch("siteEntry", [])
    verified = sites.reject { |site| site["permissionLevel"] == "siteUnverifiedUser" }.pluck("siteUrl")
    host = self.class.host
    [ "sc-domain:#{host}", "https://#{host}/", "https://www.#{host}/" ].find { |property| verified.include?(property) } ||
      raise(Harness::Metrics::Error, "Esa cuenta de Google no tiene acceso a #{host} en Search Console.")
  end

  def pages
    queries = rows("page", "query")
    rows("page").to_h do |path, rows|
      top = queries.fetch(path, []).max_by(QUERIES) { |row| row["impressions"] }.map { |row| { "query" => row["keys"].last.truncate(120), **totals([ row ]) } }
      page = totals(rows)
      [ path, { "impressions" => page["impressions"], "google_clicks" => page["clicks"], "position" => page["position"], "queries" => top } ]
    end
  end

  private
    def rows(*dimensions)
      last_day = Time.current.in_time_zone("America/Los_Angeles").to_date - DELAY
      query = { startDate: last_day - (Harness::Metrics::DAYS - 1), endDate: last_day, dimensions:, rowLimit: 250 }
      path = "/webmasters/v3/sites/#{ERB::Util.url_encode(@property)}/searchAnalytics/query"
      found = request { |http| http.post(path, query.to_json, headers) }.fetch("rows", [])
      found.group_by { |row| path_of(row["keys"].first) }.except(nil)
    end

    # A domain property mixes every address of the site, and an old one can still hold results.
    def path_of(url)
      uri = URI.parse(url)
      Harness::Metrics.public_path(uri.path) if uri.host&.delete_prefix("www.") == self.class.host
    rescue URI::Error
      nil
    end

    def totals(rows)
      impressions = rows.sum { |row| row["impressions"] }
      position = rows.sum { |row| row["position"] * row["impressions"] } / impressions.to_f if impressions.positive?
      { "impressions" => impressions.to_i, "clicks" => rows.sum { |row| row["clicks"] }.to_i, "position" => position&.round(1) }
    end

    def request(&)
      connect("www.googleapis.com", 443, use_ssl: true) { |http| parse(yield(http)) }
    end

    def headers
      @headers ||= { "Authorization" => "Bearer #{Authorization.new(http: @http).access_token(@refresh_token)}", "Content-Type" => "application/json" }
    rescue GoogleAuthorization::Error
      raise Harness::Metrics::Error, "Google retiró el permiso. Volvé a conectar Search Console.", cause: nil
    end

    def reject(response)
      reason = JSON.parse(response.body).dig("error", "errors", 0, "reason")
      if reason == "accessNotConfigured"
        raise Harness::Metrics::Error, "Activá la API de Search Console en tu proyecto de Google Cloud y volvé a conectar."
      end
      raise Harness::Metrics::Error, "Google no dio acceso a los datos de Search Console."
    end
end
