# Reads the self-hosted Plausible (see docs/PLAUSIBLE.md) through its Stats API v2.
class Harness::Plausible < Harness::Metrics::Client
  NAME = "Plausible"
  AIRBNB_GOAL = "Airbnb listing click"

  def self.available?
    backend.present? && domain.present?
  end

  def self.backend = ENV["PLAUSIBLE_BACKEND_URL"]
  def self.domain = ENV["PLAUSIBLE_DOMAIN"]

  def initialize(api_key, domain = nil, **)
    @api_key, @domain = api_key, domain || self.class.domain
    super(**)
  end

  def verify_property
    pages
    @domain
  end

  def pages
    visits = by_page(metrics: %w[ visitors pageviews ], order_by: [ %w[ visitors desc ] ])
    clicks = airbnb_clicks
    visits.to_h do |path, (visitors, pageviews)|
      page = { "visitors" => visitors, "pageviews" => pageviews }
      page["airbnb_clicks"] = clicks.fetch(path, [ 0 ]).first if clicks
      [ path, page ]
    end
  end

  private
    # Plausible rejects a goal that nobody created in its settings.
    def airbnb_clicks
      by_page(metrics: %w[ events ], filters: [ [ "is", "event:goal", [ AIRBNB_GOAL ] ] ])
    rescue Harness::Metrics::Rejected
      nil
    end

    def by_page(**query)
      results = post(site_id: @domain, date_range: "#{Harness::Metrics::DAYS}d", dimensions: %w[ event:page ], **query).fetch("results")
      results.each_with_object({}) do |row, pages|
        path = Harness::Metrics.public_path(row["dimensions"].first)
        pages[path] ||= row["metrics"] if path
      end
    end

    def post(query)
      raise Harness::Metrics::Error, "Falta configurar Plausible en el servidor." unless self.class.available?

      uri = URI(self.class.backend)
      connect(uri.host, uri.port, use_ssl: uri.scheme == "https") do |http|
        parse http.post("/api/v2/query", query.to_json, "Authorization" => "Bearer #{@api_key}", "Content-Type" => "application/json")
      end
    end

    def reject(response)
      case response.code
      when "400" then raise Harness::Metrics::Rejected, "Plausible rechazó la consulta."
      when "401", "403" then raise Harness::Metrics::Error, "Plausible rechazó la clave. Revisá que sea de la API de estadísticas."
      else raise Harness::Metrics::Error, "Plausible no pudo responder. Volvé a intentar en unos minutos."
      end
    end
end
