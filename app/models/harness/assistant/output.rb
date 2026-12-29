class Harness::Assistant::Output
  INVALID = "La respuesta quedó incompleta. Probá con un pedido más breve."
  FIELDS = {
    "event" => { "title" => 180, "starts_at" => 40, "area" => 80, "address" => 300, "summary" => 500, "description" => 3000, "source_url" => 2048 },
    "attraction" => { "title" => 180, "area" => 80, "address" => 300, "summary" => 500, "description" => 3000, "source_url" => 2048 },
    "article" => { "title" => 180, "excerpt" => 500, "body" => 16_000, "meta_description" => 160 },
    "seo" => { "excerpt" => 500, "meta_description" => 160 }
  }.freeze
  LISTS = { "event" => "events", "attraction" => "attractions", "article" => "proposals", "seo" => "proposals" }.freeze
  LIMITS = { "event" => 5, "attraction" => 5, "article" => 1, "seo" => 1 }.freeze
  SOURCE = { "fact" => 300, "url" => 2048 }.freeze

  # These can lose a few words. A shortened title, date or body would change the meaning.
  SUMMARIES = %w[ excerpt meta_description summary ].freeze

  def initialize(turn)
    @kinds = Array(Harness::Proposal::KINDS[turn.role])
    @kinds = [] if turn.role == "seo" && turn.reference["kind"] != "article"
    @cites = turn.role == "writing" && turn.searches?
    @reference = turn.reference.fetch("data", {})
  end

  def schema
    lists = @kinds.to_h { |kind| [ LISTS.fetch(kind), { type: "array", items: item(kind) } ] }
    object({ "answer" => { type: "string" } }.merge(lists))
  end

  def read(message)
    invalid! unless message.finish_reason == :stop
    payload = message.parsed
    invalid! unless payload.is_a?(Hash) && text?(payload["answer"], 8000)
    items = proposals(payload)

    if message.server_tool_calls.any? { |call| failed_search?(call) }
      raise Harness::Assistant::Error, "Falló la búsqueda web. Revisá los permisos de la conexión y volvé a intentarlo."
    end
    answer = payload["answer"].strip
    answer, items = verify(answer, items, message) if @kinds.include?("event")
    items.each { |item| item[:data] = cite(item[:data], message) } if @cites

    { answer:, proposals: items }
  rescue JSON::ParserError
    invalid!
  end

  private
    def proposals(payload)
      invalid! if payload.except("answer", "proposals", *LISTS.values_at(*@kinds)).any?
      invalid! if @kinds.empty? && payload["proposals"].present?

      @kinds.flat_map do |kind|
        items = payload.fetch(LISTS.fetch(kind), [])
        invalid! unless items.is_a?(Array) && items.size <= LIMITS.fetch(kind)
        items = items.map { |data| { kind:, data: shorten(kind, data) } }
        invalid! unless kind.in?(%w[ event attraction ]) || items.all? { |item| valid_fields?(**item) }
        items
      end
    end

    def verify(answer, items, message)
      return [ "#{answer}\n\nSin búsqueda web en esta respuesta.", items ] if message.server_tool_calls.empty? && items.empty?

      sources = message.web_sources.index_by(&:url)
      verified = items.filter_map { |item| verified_entry(**item, sources:) }
      answer = "Omití las fichas cuya fecha, lugar o fuente no pude verificar." if verified.size < items.size
      answer = "No encontré fuentes para verificar lo que pediste. Probá con otra fecha o lugar." if sources.empty?
      [ answer, verified ]
    end

    # Running out of searches is a limit of ours. The earlier results are still good.
    def failed_search?(call)
      case call.type
      when "web_search_tool_result" then call.result.is_a?(Hash) && call.result["error_code"] != "max_uses_exceeded"
      when "web_search_call" then call.raw["status"] != "completed"
      end
    end

    def item(kind)
      fields = FIELDS.fetch(kind).transform_values { |limit| text(limit) }
      fields["sources"] = { type: "array", items: object(SOURCE.transform_values { |limit| text(limit) }) } if @cites
      object(fields)
    end

    def text(limit)
      { type: "string", description: "Hasta #{limit} caracteres." }
    end

    def object(properties)
      { type: "object", properties:, required: properties.keys, additionalProperties: false }
    end

    def verified_entry(kind:, data:, sources:)
      return unless valid_fields?(kind:, data:)
      source = sources[data["source_url"]]
      return unless source && (host = secure_host(source.url))

      data = data.merge("source_title" => source.title.to_s.truncate(180).presence || host)
      return { kind:, data: } if kind == "attraction"

      starts_at = DateTime.rfc3339(data["starts_at"])
      return unless starts_at.future? && starts_at.utc_offset == starts_at.in_time_zone.utc_offset

      { kind:, data: data.merge("starts_at" => starts_at.iso8601) }
    rescue ArgumentError
      nil
    end

    # A fact whose page was not in the results keeps its place without a link, so the host checks it.
    def cite(data, message)
      pages = message.web_sources.to_h { |source| [ source.url, source.title ] }
      pages[@reference["source_url"]] ||= @reference["source_title"] if @reference["source_url"]

      data.merge("sources" => data["sources"].map do |source|
        fact = { "fact" => source["fact"].strip.truncate(SOURCE["fact"]) }
        host = secure_host(source["url"]) if pages.key?(source["url"])
        next fact unless host

        fact.merge("url" => source["url"], "title" => pages[source["url"]].to_s.truncate(180).presence || host)
      end)
    end

    def secure_host(url)
      url = URI.parse(url)
      url.host if url.is_a?(URI::HTTPS) && url.host.present? && url.userinfo.nil?
    rescue URI::Error
      nil
    end

    def valid_fields?(kind:, data:)
      fields = FIELDS.fetch(kind)
      return false unless data.is_a?(Hash) && fields.all? { |key, limit| text?(data[key], limit) }
      return data.size == fields.size unless @cites

      data.size == fields.size + 1 && data["sources"].is_a?(Array) && data["sources"].all? { |source| source?(source) }
    end

    def source?(source)
      source.is_a?(Hash) && source.size == SOURCE.size && source["fact"].is_a?(String) && source["fact"].present? && source["url"].is_a?(String)
    end

    def shorten(kind, data)
      return data unless data.is_a?(Hash)

      data.to_h do |key, value|
        limit = FIELDS.dig(kind, key) if SUMMARIES.include?(key) && value.is_a?(String)
        [ key, limit ? value.strip.truncate(limit, separator: " ", omission: "…") : value ]
      end
    end

    def text?(value, limit)
      value.is_a?(String) && value.present? && value.length <= limit
    end

    def invalid!
      raise Harness::Assistant::Error, INVALID, cause: nil
    end
end
