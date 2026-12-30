require "test_helper"
require "support/harness_provider"

class HarnessAssistantTest < ActiveSupport::TestCase
  include HarnessProvider

  Credential = Data.define(:provider)
  Turn = Data.define(:role, :bot_name, :instructions, :prompt, :history, :reference, :credential, :model_id) do
    def chat
      Harness::Provider.fetch(credential.provider).chat(api_key: "private-value", role:, model_id:)
    end

    def searches? = Harness::Provider.fetch(credential.provider).searches?(role:, model_id:)
    def scheduled? = false
    def track(message) = nil
    def measure = { "sources" => { "plausible" => "ok" }, "pages" => [ { "path" => "/blog/verano-en-encarnacion", "visitors" => 4123 } ] }
  end
  Previous = Data.define(:prompt, :bot_name, :answer, :proposals, :reference)
  Proposal = Data.define(:kind, :data)

  test "Agenda only trusts a future event linked to an actual HTTPS result from this search" do
    event = concert
    unsafe = "https://agenda.example.org@evil.example.org/guitarra"
    results = [ event["source_url"], unsafe ].map { |url| { type: "web_search_result", url:, title: "Agenda de la ciudad" } }
    respond_with({ answer: "Hay cinco eventos.", attractions: [], events: [
      event, event.merge("source_url" => unsafe), event.merge("source_url" => "https://inventada.example.org/"),
      event.merge("starts_at" => "2030-02-30T15:30:00-03:00"), event.merge("starts_at" => 1.day.ago.iso8601)
    ] }, search: results)

    reply = ask("research")
    assert_equal "claude-sonnet-5-6", @provider_request["model"]
    assert_equal "web_search", @provider_request["tools"].sole["name"]
    assert_equal 4, @provider_request["tools"].sole["max_uses"]
    assert_equal "Encarnación", @provider_request["tools"].sole.dig("user_location", "city")
    refute @provider_request["tools"].sole["user_location"].key?("country"), "Anthropic rejects PY as a country"
    assert_equal "json_schema", @provider_request.dig("output_config", "format", "type")
    assert_equal({ kind: "event", data: event.merge("source_title" => "Agenda de la ciudad") }, reply[:proposals].sole)
    assert_match(/verificar/, reply[:answer])
    refute_includes reply[:answer], "cinco"
  end

  test "Agenda proposes places across Itapúa next to the events, each with its own verified source" do
    place = { "title" => "Molino de Hohenau", "area" => "Hohenau", "address" => "Ruta 6, km 38", "summary" => "Un molino histórico.",
      "description" => "Se visita de mañana.", "source_url" => "https://turismo.example.org/molino" }
    results = [ concert["source_url"], place["source_url"] ].map { |url| { type: "web_search_result", url:, title: "Agenda" } }
    respond_with({ answer: "Encontré un concierto y un molino.", events: [ concert ],
      attractions: [ place, place.merge("source_url" => "https://inventada.example.org/") ] }, search: results)

    reply = ask("research")
    assert_equal %w[ event attraction ], reply[:proposals].pluck(:kind)
    assert_equal place.merge("source_title" => "Agenda"), reply[:proposals].last[:data]
    assert_match(/verificar/, reply[:answer])
    assert_includes @provider_request["system"].to_json, "Trinidad"
  end

  test "running out of searches keeps what was already found" do
    results = [ { type: "web_search_result", url: concert["source_url"], title: "Agenda" } ]
    respond_with({ answer: "Un concierto.", events: [ concert ], attractions: [] }, search: results, exhausted: true)
    assert_equal "Noche de guitarra", ask("research")[:proposals].sole.dig(:data, "title")
  end

  test "writing searches the web and ties each fact to a page it actually found" do
    bus = { "fact" => "El colectivo sale cada hora.", "url" => "https://transporte.example.org/ruta-6" }
    event = { "fact" => "Empieza a las 20.", "url" => "https://agenda.example.org/guitarra" }
    invented = { "fact" => "La entrada cuesta 20.000 guaraníes.", "url" => "https://inventada.example.org/" }
    article = { "title" => "Guitarras", "excerpt" => "Música.", "body" => "Cómo llegar.", "meta_description" => "Concierto." }
    respond_with({ answer: "Listo.", proposals: [ article.merge("sources" => [ bus, event, invented ]) ] },
      search: [ { type: "web_search_result", url: bus["url"], title: "Horarios" } ])

    reference = { "kind" => "event", "data" => { "title" => "Guitarras", "source_url" => event["url"], "source_title" => "Agenda" } }
    data = ask("writing", reference:)[:proposals].sole[:data]
    assert_equal "web_search", @provider_request["tools"].sole["name"]
    assert_equal article, data.except("sources")
    assert_equal [ bus.merge("title" => "Horarios"), event.merge("title" => "Agenda"), invented.slice("fact") ], data["sources"]
  end

  test "a failed search does not pass off an article as researched" do
    respond_with({ answer: "Listo.", proposals: [] }, search: { type: "web_search_tool_result_error", error_code: "unavailable" })
    assert_match(/búsqueda web/, assert_raises(Harness::Assistant::Error) { ask("writing") }.message)
  end

  test "writing still works without search on other models, and is told not to invent the facts" do
    article = { "title" => "Título", "excerpt" => "Extracto", "body" => "Artículo", "meta_description" => "Resumen" }
    respond_with({ answer: "Listo.", proposals: [ article ] })
    reply = ask("writing", model_id: "claude-otro-modelo")
    assert_nil @provider_request["tools"]
    refute_includes @provider_request.dig("output_config", "format").to_json, "sources"
    assert_includes @provider_request["system"].to_json, "No tenés acceso a la web"
    assert_equal article, reply[:proposals].sole[:data]
    refute Harness::Provider.fetch("gemini").searches?(role: "writing", model_id: "gemini-3.8-flash")
  end

  test "a search error or an absent source cannot turn a claim into a finding" do
    respond_with({ answer: "Concierto garantizado.", events: [], attractions: [] }, search: { type: "web_search_tool_result_error", error_code: "unavailable" })
    respond_with({ answer: "Concierto garantizado.", events: [], attractions: [] }, search: [])
    assert_match(/búsqueda/, assert_raises(Harness::Assistant::Error) { ask("research") }.message)
    reply = ask("research")
    assert_match(/fuentes/, reply[:answer])
    assert_empty reply[:proposals]
  end

  test "OpenAI research only proposes events returned by a completed Responses search" do
    event = concert
    other = "https://otro.example.org/concierto"
    calls = [
      { type: "web_search_call", id: "ws_1", status: "completed",
        action: { type: "search", query: "Encarnación", sources: [ { type: "url", url: event["source_url"] } ] } },
      { type: "web_search_call", id: "ws_2", status: "completed", action: { type: "open_page", url: other } }
    ]
    openai_response({ answer: "Hay dos eventos.", attractions: [], events: [ event, event.merge("source_url" => other) ] }, calls:)
    reply = ask("research", provider: "openai")
    assert_equal "gpt-5.4-mini", @provider_request["model"]
    assert_equal false, @provider_request["store"]
    assert_includes @provider_request["include"], "web_search_call.action.sources"
    assert_equal 4, @provider_request["max_tool_calls"]
    assert_equal "web_search", @provider_request["tools"].sole["type"]
    assert_equal "Encarnación", @provider_request["tools"].sole.dig("user_location", "city")
    refute @provider_request["tools"].sole.key?("max_uses")
    refute @provider_request["tools"].sole["user_location"].key?("country")
    assert_equal "json_schema", @provider_request.dig("text", "format", "type")
    assert_equal true, @provider_request.dig("text", "format", "strict")
    assert_equal "array", @provider_request.dig("text", "format", "schema", "properties", "events", "type")
    assert_equal({ kind: "event", data: event.merge("source_title" => "agenda.example.org") }, reply[:proposals].sole)
    assert_match(/verificar/, reply[:answer])
  end

  test "a failed OpenAI search is not mistaken for a completed one" do
    calls = [ { type: "web_search_call", id: "ws_1", status: "failed", action: { type: "search", query: "Encarnación" } } ]
    openai_response({ answer: "Concierto confirmado.", events: [], attractions: [] }, calls:)
    error = assert_raises(Harness::Assistant::Error) { ask("research", provider: "openai") }
    assert_match(/búsqueda web/, error.message)
    refute_match(/Anthropic|private-value/, error.message)
  end

  test "Gemini uses its own authenticated endpoint and schema without web search" do
    @http.post("https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent") do |env|
      assert_equal "private-value", env.request_headers["x-goog-api-key"]
      refute env.request_headers.key?("Authorization")
      refute_includes env.url.to_s, "private-value"
      refute_includes env.body, "private-value"
      body = JSON.parse(env.body)
      assert_equal "application/json", body.dig("generationConfig", "responseMimeType")
      assert_equal [ "answer" ], body.dig("generationConfig", "responseJsonSchema", "required")
      assert_nil body["tools"]
      content = { role: "model", parts: [ { text: { answer: "Puedo ayudarte." }.to_json } ] }
      result = { candidates: [ { content:, finishReason: "STOP" } ] }
      [ 200, { "Content-Type" => "application/json" }, result.to_json ]
    end
    assert_equal({ answer: "Puedo ayudarte.", proposals: [] }, ask("assistant", provider: "gemini"))
  end

  test "writing receives the selected event and the preceding messages" do
    data = { "title" => "Noche de guitarra", "source_url" => "https://agenda.example.org/guitarra",
      "description" => ("a" * 2500) + "Fin de la ficha" }
    history = [ Previous.new("¿Qué hay en enero?", "Agenda", "Dos conciertos", [ Proposal.new("event", data) ], {}) ]
    article = { "title" => "Guitarras en la plaza", "excerpt" => "Escuchá música.", "body" => "Un plan para enero.",
      "meta_description" => "Concierto en la Plaza de Armas de Encarnación.", "sources" => [] }
    respond_with({ answer: "Preparé el borrador.", proposals: [ article ] })

    reply = ask("writing", history:, reference: { "kind" => "event", "data" => data })
    assert_equal({ kind: "article", data: article }, reply[:proposals].sole)
    assert_includes @provider_request["messages"].first.to_json, "enero"
    assert_includes @provider_request["messages"].second.to_json, "Dos conciertos"
    refute_includes @provider_request["messages"].second.to_json, "Fin de la ficha"
    assert_includes @provider_request["messages"].last.to_json, "Fin de la ficha"
    assert_includes @provider_request["messages"].last.to_json, data["source_url"]
  end

  test "a follow-up can refer to a selection from an earlier message without sending internal IDs" do
    previous = { "kind" => "event", "proposal_id" => 35, "data" => { "title" => "Festival del lapacho" } }
    history = [ Previous.new("Prepará una nota", "Redacción", "¿A quién va dirigida?", [], previous) ]
    respond_with({ answer: "Entendido.", proposals: [] })
    ask("writing", history:)
    earlier = @provider_request["messages"].first.to_json
    assert_includes earlier, "Festival del lapacho"
    refute_includes earlier, "proposal_id"
  end

  test "SEO uses public routes and the selected article without server metadata or other drafts" do
    GuideEntry.create!(kind: "event", title_es: "Concierto del río", published: true, starts_at: 2.days.from_now)
    GuideEntry.create!(kind: "event", title_es: "Evento privado", published: false, starts_at: 2.days.from_now)
    GuideEntry.create!(kind: "attraction", title_es: "Museo local", published: true)
    properties(:lago).update!(airbnb_public_url: "https://www.airbnb.com/rooms/4101", wifi_name: "Privado")
    metadata = { "excerpt" => "Música en la plaza.", "meta_description" => "Un plan para el fin de semana." }
    respond_with({ answer: "Incluí el horario de apertura.", proposals: [ metadata ] })
    reply = ask("seo", reference: { "kind" => "article", "data" => { "title" => "Mi selección", "guest_name" => "hidden-guest" },
      "post_id" => 42, "post_version" => "private-version" })

    assert_equal({ kind: "seo", data: metadata }, reply[:proposals].sole)
    assert_nil @provider_request["tools"]
    prompt = @provider_request["messages"].to_json
    assert_includes prompt, "Mi selección"
    assert_includes prompt, "/blog/verano-en-encarnacion"
    assert_includes prompt, "/events/concierto-del-rio"
    assert_includes prompt, "/things-to-do/museo-local"
    assert_includes prompt, "/properties/casa-del-lago"
    assert_includes prompt, I18n.t("site.default_title")
    refute_includes prompt, properties(:bosque).name
    refute_includes prompt, properties(:lago).wifi_name
    refute_includes prompt, properties(:lago).calendar_token
    refute_includes prompt, properties(:lago).airbnb_public_url
    refute_includes prompt, calendar_sources(:lago_airbnb).ical_url
    refute_includes prompt, "private-version"
    refute_includes prompt, "hidden-guest"
    refute_includes prompt, properties(:lago).guide_token
    refute_includes prompt, "post_id"
    refute_includes prompt, "Evento privado"
    refute_includes prompt, posts(:borrador).title_es
  end

  test "only SEO receives the measurements of the site" do
    respond_with({ answer: "La nota de verano es la más leída." })
    ask("seo")
    assert_includes @provider_request["messages"].to_json, "4123"
    assert_match(/mediciones/, @provider_request["system"].to_json)

    respond_with({ answer: "Listo." })
    ask("assistant")
    refute_includes @provider_request["messages"].to_json, "4123"
  end

  test "a clarification can be answered without claiming a web search" do
    respond_with({ answer: "¿Para qué fecha?", events: [], attractions: [] })
    reply = ask("research")
    assert_includes reply[:answer], "¿Para qué fecha?"
    assert_includes reply[:answer], "Sin búsqueda web"
    assert_empty reply[:proposals]
  end

  test "a request rejected by Anthropic makes the search settings actionable" do
    @http.post("/v1/messages") do
      [ 400, { "Content-Type" => "application/json" }, { type: "error", error: { message: "private-value" } }.to_json ]
    end
    error = assert_raises(Harness::Assistant::Error) { ask("research") }
    assert_match(/búsqueda web/, error.message)
    refute_includes error.message, "private-value"
  end

  test "only a selected article allows a metadata proposal" do
    respond_with({ answer: "Revisá los enlaces." })
    assert_equal({ answer: "Revisá los enlaces.", proposals: [] }, ask("seo"))
    respond_with({ answer: "Cambio", proposals: [ { excerpt: "Uno", meta_description: "Dos" } ] })
    assert_raises(Harness::Assistant::Error) { ask("seo") }
  end

  test "an assistant can chat but cannot promote its role" do
    respond_with({ answer: "Puedo ayudarte." })
    assert_equal({ answer: "Puedo ayudarte.", proposals: [] }, ask("assistant"))
    assert_nil @provider_request["tools"]
    refute_includes @provider_request["messages"].to_json, posts(:verano).title_es
    respond_with({ answer: "Hice cambios.", proposals: [ { kind: "article", published: true } ] })
    assert_raises(Harness::Assistant::Error) { ask("assistant") }
  end

  test "incomplete or invalid responses never yield drafts" do
    article = { title: "Título", excerpt: "Extracto", body: "Artículo", meta_description: "Resumen", sources: [] }
    [ nil, "malformed", { answer: "", proposals: [] }, { answer: "Listo", proposals: [ article.merge(published: true) ] },
      { answer: "Listo", proposals: [ article.merge(title: "a" * 181) ] } ].each do |payload|
      respond_with(payload)
      assert_raises(Harness::Assistant::Error) { ask("writing") }
    end
    respond_with({ answer: "Listo", proposals: [ article ] }, stop_reason: "max_tokens")
    assert_raises(Harness::Assistant::Error) { ask("writing") }
    openai_response({ answer: "Listo", proposals: [ article ] }, status: "incomplete")
    assert_raises(Harness::Assistant::Error) { ask("writing", provider: "openai") }
  end

  test "a summary over its limit is shortened between words instead of losing the article" do
    article = { "title" => "Título", "excerpt" => "Extracto", "body" => "Artículo", "meta_description" => "playa " * 30, "sources" => [] }
    respond_with({ answer: "Listo", proposals: [ article ] })
    data = ask("writing")[:proposals].sole[:data]
    assert_operator data["meta_description"].length, :<=, 160
    assert_match(/playa…\z/, data["meta_description"])
    assert_equal article.except("meta_description"), data.except("meta_description")
  end

  test "a provider echoing a key cannot put it into a saved answer or event source" do
    openai_response({ answer: "Tu clave es private-value." })
    event = concert
    results = [ { type: "web_search_result", url: event["source_url"], title: "private-value" } ]
    respond_with({ answer: "Listo", events: [ event ], attractions: [] }, search: results)

    error = assert_raises(Harness::Assistant::Error) { ask("assistant", provider: "openai") }
    refute_includes error.full_message, "private-value"
    error = assert_raises(Harness::Assistant::Error) { ask("research") }
    refute_includes error.full_message, "private-value"
  end

  test "provider errors omit rejected credentials" do
    @http.post("/v1/messages") do
      [ 401, { "Content-Type" => "application/json" }, { type: "error", error: { message: "private-value" } }.to_json ]
    end
    error = assert_raises(Harness::Assistant::Error) { ask("writing") }
    assert_match(/clave/, error.message)
    refute_includes error.message, "private-value"
    assert_nil error.cause
  end

  test "OpenAI access errors do not disclose the rejected key or provider response" do
    previous_logger = RubyLLM.config.logger
    log = StringIO.new
    RubyLLM.config.logger = Logger.new(log, level: :debug)
    @http.post("https://api.openai.com/v1/responses") do |env|
      error = { message: "Invalid key: #{env.request_headers.fetch('Authorization')}", code: "invalid_api_key" }
      [ 401, { "Content-Type" => "application/json" }, { error: }.to_json ]
    end
    error = assert_raises(Harness::Assistant::Error) { ask("writing", provider: "openai") }
    assert_match(/clave/, error.message)
    refute_match(/Anthropic|private-value|Bearer/, error.full_message)
    assert_nil error.cause
    assert_includes log.string, "/v1/responses"
    refute_match(/private-value|Bearer|Respondé en español/, log.string)
  ensure
    RubyLLM.config.logger = previous_logger
  end

  test "a rate limit is recoverable and does not trigger extra requests" do
    attempts = 0
    @http.post("/v1/messages") do
      attempts += 1
      [ 429, { "Content-Type" => "application/json" }, { type: "error", error: { message: "private-value" } }.to_json ]
    end
    error = assert_raises(Harness::Assistant::Error) { ask("assistant") }
    assert_match(/límite/, error.message)
    assert_equal 1, attempts
  end

  test "OpenRouter sends a structured, tool-free chat to the explicitly selected model" do
    @http.post("https://openrouter.ai/api/v1/chat/completions") do |env|
      assert_equal "Bearer private-value", env.request_headers["Authorization"]
      refute_includes env.body, "private-value"
      request = JSON.parse(env.body)
      assert_equal "openai/gpt-5.4-mini", request["model"]
      assert_equal true, request.dig("provider", "require_parameters")
      assert_equal "json_schema", request.dig("response_format", "type")
      assert_nil request["tools"]
      answer = { answer: "Hola" }.to_json
      choice = { message: { role: "assistant", content: answer }, finish_reason: "stop", index: 0 }
      [ 200, { "Content-Type" => "application/json" }, { model: request["model"], choices: [ choice ] }.to_json ]
    end
    assert_equal "Hola", ask("assistant", provider: "openrouter").fetch(:answer)
  end

  private
    def concert
      { "title" => "Noche de guitarra", "starts_at" => 2.days.from_now.iso8601,
        "source_url" => "https://agenda.example.org/guitarra", "area" => "Encarnación", "address" => "Plaza de Armas",
        "summary" => "Concierto en la plaza.", "description" => "Concierto al aire libre." }
    end

    def ask(role, history: [], reference: {}, provider: "anthropic", model_id: Harness::Provider.fetch(provider).models.first)
      turn = Turn.new(role, "Mi bot", "Buscá en la web.", "Respondé en español.", history, reference, Credential.new(provider), model_id)
      Harness::Assistant.reply(turn)
    end

    def openai_response(payload, calls: [], status: "completed")
      @http.post("https://api.openai.com/v1/responses") do |env|
        assert_equal "Bearer private-value", env.request_headers["Authorization"]
        refute_includes env.body, "private-value"
        @provider_request = JSON.parse(env.body)
        message = { type: "message", role: "assistant", content: [ { type: "output_text", text: payload.to_json } ] }
        result = { status:, model: @provider_request.fetch("model"), output: [ *calls, message ] }
        [ 200, { "Content-Type" => "application/json" }, result.to_json ]
      end
    end
end
