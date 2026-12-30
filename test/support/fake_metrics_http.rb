# Stands in for Net::HTTP and answers like Plausible, Google OAuth and Search Console.
class FakeMetricsHttp
  Response = Struct.new(:code, :body)
  Rejected = Class.new(StandardError)

  attr_reader :requests
  attr_accessor :pages, :clicks, :sites, :search_pages, :search_queries, :failures

  def initialize
    @requests = []
    @failures = {}
    @pages = [ [ "/blog/verano-en-encarnacion", 40, 65 ] ]
    @clicks = [ [ "/blog/verano-en-encarnacion", 3 ] ]
    @sites = [ { siteUrl: "sc-domain:encarstays.com", permissionLevel: "siteOwner" } ]
    @search_pages = [ [ "https://encarstays.com/blog/verano-en-encarnacion", 4, 900, 11.26 ] ]
    @search_queries = [ [ "https://encarstays.com/blog/verano-en-encarnacion", "playas encarnacion", 2, 500, 9.0 ] ]
  end

  def start(host, _port = nil, **)
    raise SocketError if failures[host] == :unreachable
    @host = host
    yield self
  end

  def get(path, headers = {})
    answer(path, nil, headers) { { siteEntry: sites } }
  end

  def post(path, body, headers = {})
    answer(path, body, headers) do
      case path
      when "/token" then { scope: "https://www.googleapis.com/auth/webmasters.readonly", refresh_token: "renew", access_token: "short" }
      when "/api/v2/query" then plausible(JSON.parse(body))
      else search_console(JSON.parse(body))
      end
    end
  end

  def bodies(host)
    requests.select { |request| request[:host] == host && request[:body] }.map { |request| JSON.parse(request[:body]) }
  end

  private
    def answer(path, body, headers)
      requests << { host: @host, path:, body:, headers: }
      failure = failures[path] || failures[@host]
      return Response.new(failure.first.to_s, failure.last.to_json) if failure

      Response.new("200", yield.to_json)
    rescue Rejected
      Response.new("400", { error: "The goal is not configured for this site" }.to_json)
    end

    def plausible(query)
      if query["filters"].present?
        return { results: clicks.map { |path, count| { dimensions: [ path ], metrics: [ count ] } } }
      end
      { results: pages.map { |path, *metrics| { dimensions: [ path ], metrics: } } }
    end

    def search_console(query)
      rows = query["dimensions"] == [ "page" ] ? search_pages : search_queries
      keys = query["dimensions"].size
      { rows: rows.map { |row| { keys: row.first(keys), clicks: row[keys], impressions: row[keys + 1], ctr: 0.1, position: row[keys + 2] } } }
    end
end
