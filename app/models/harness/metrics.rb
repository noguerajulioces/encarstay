# What the site measured in the last weeks, one row per public page.
class Harness::Metrics
  class Error < StandardError; end
  class Rejected < Error; end

  DAYS = 28
  PAGES = 25

  # Visits also include private links with tokens and booking codes. Only these routes can leave the app.
  PUBLIC_PATH = %r{\A(?:/(?:en|pt))?(?:/(?:properties|events|things-to-do|blog)(?:/[a-z0-9-]+)?)?\z}

  def self.public_path(path)
    path = path.to_s.chomp("/")
    path.presence || "/" if path.match?(PUBLIC_PATH)
  end

  def to_h
    readings = Harness::MetricSource::NAMES.index_with { |name| sources[name]&.read }

    { "days" => DAYS, "sources" => readings.to_h { |name, pages| [ name, status(name, pages) ] }, "pages" => merge(readings.values.compact) }
  end

  private
    def sources
      @sources ||= Harness::MetricSource.all.index_by(&:name)
    end

    def status(name, pages)
      return "missing" unless sources[name]

      pages ? "ok" : "failed"
    end

    def merge(readings)
      paths = readings.flat_map(&:keys).uniq
      pages = paths.map { |path| readings.filter_map { |reading| reading[path] }.reduce({ "path" => path }, :merge) }
      pages.max_by(PAGES) { |page| page["visitors"].to_i + page["impressions"].to_i }
    end
end
