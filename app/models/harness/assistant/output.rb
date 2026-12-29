class Harness::Assistant::Output
  INVALID = "La respuesta quedó incompleta. Probá con un pedido más breve."
  FIELDS = {
    "event" => { "title" => 180, "starts_at" => 40, "address" => 300, "summary" => 500, "description" => 3000, "source_url" => 2048 },
    "article" => { "title" => 180, "excerpt" => 500, "body" => 16_000, "meta_description" => 160 },
    "seo" => { "excerpt" => 500, "meta_description" => 160 }
  }.freeze

  # These can lose a few words. A shortened title, date or body would change the meaning.
  SUMMARIES = %w[ excerpt meta_description summary ].freeze

  def initialize(turn)
    @kind = Harness::Proposal::KINDS[turn.role]
    @kind = nil if @kind == "seo" && turn.reference["kind"] != "article"
  end

  def schema
    properties = { "answer" => { type: "string" } }
    if @kind
      fields = FIELDS.fetch(@kind).transform_values { |limit| { type: "string", description: "Hasta #{limit} caracteres." } }
      properties["proposals"] = { type: "array", items: object(fields) }
    end
    object(properties)
  end

  def read(message)
    invalid! unless message.finish_reason == :stop
    payload = message.parsed
    invalid! unless payload.is_a?(Hash) && text?(payload["answer"], 8000)
    invalid! if payload.except("answer", "proposals").any?
    items = payload.fetch("proposals", [])
    invalid! unless items.is_a?(Array) && items.size <= (@kind == "event" ? 5 : 1)
    invalid! if @kind.nil? && items.any?
    items = items.map { |data| shorten(data) }

    answer = payload["answer"].strip
    if @kind == "event" && message.server_tool_calls.empty? && items.empty?
      answer = "#{answer}\n\nSin búsqueda web en esta respuesta."
    elsif @kind == "event"
      if message.server_tool_calls.any? { |call| failed_search?(call) }
        raise Harness::Assistant::Error, "Falló la búsqueda web. Revisá los permisos de la conexión y volvé a intentarlo."
      end
      sources = message.web_sources.index_by(&:url)
      events = items.filter_map { |data| event(data, sources) }
      answer = "Omití los eventos cuya fecha, lugar o fuente no pude verificar." if events.size < items.size
      answer = "No encontré fuentes para verificar los eventos. Probá con otra fecha o lugar." if sources.empty?
      items = events
    else
      invalid! unless items.all? { |data| valid_fields?(data) }
    end

    { answer:, proposals: items.map { |data| { kind: @kind, data: } } }
  rescue JSON::ParserError
    invalid!
  end

  private
    def failed_search?(call)
      case call.type
      when "web_search_tool_result" then call.result.is_a?(Hash)
      when "web_search_call" then call.raw["status"] != "completed"
      end
    end

    def object(properties)
      { type: "object", properties:, required: properties.keys, additionalProperties: false }
    end

    def event(data, sources)
      return unless valid_fields?(data)
      source = sources[data["source_url"]]
      return unless source

      url = URI.parse(source.url)
      return unless url.is_a?(URI::HTTPS) && url.host.present? && url.userinfo.nil?
      starts_at = DateTime.rfc3339(data["starts_at"])
      return unless starts_at.future? && starts_at.utc_offset == starts_at.in_time_zone.utc_offset

      data.merge("starts_at" => starts_at.iso8601, "source_title" => source.title.to_s.truncate(180).presence || url.host)
    rescue URI::Error, ArgumentError
      nil
    end

    def valid_fields?(data)
      fields = FIELDS.fetch(@kind)
      data.is_a?(Hash) && data.size == fields.size && fields.all? { |key, limit| text?(data[key], limit) }
    end

    def shorten(data)
      return data unless data.is_a?(Hash)

      data.to_h do |key, value|
        limit = FIELDS.dig(@kind, key) if SUMMARIES.include?(key) && value.is_a?(String)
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
