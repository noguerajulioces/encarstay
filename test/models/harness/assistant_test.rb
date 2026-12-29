require "test_helper"
require "support/harness_provider"

class HarnessAssistantTest < ActiveSupport::TestCase
  include HarnessProvider

  Turn = Data.define(:role, :bot_name, :instructions, :prompt, :history, :reference)
  Previous = Data.define(:prompt, :bot_name, :answer, :proposals, :reference)
  Proposal = Data.define(:kind, :data)

  test "Agenda only trusts a future event linked to an actual HTTPS result from this search" do
    event = { "title" => "Noche de guitarra", "starts_at" => 2.days.from_now.iso8601,
      "source_url" => "https://agenda.example.org/guitarra", "address" => "Plaza de Armas",
      "summary" => "Concierto en la plaza.", "description" => "Concierto al aire libre." }
    unsafe = "https://agenda.example.org@evil.example.org/guitarra"
    results = [ event["source_url"], unsafe ].map { |url| { type: "web_search_result", url:, title: "Agenda de la ciudad" } }
    respond_with({ answer: "Hay cinco eventos.", proposals: [
      event, event.merge("source_url" => unsafe), event.merge("source_url" => "https://inventada.example.org/"),
      event.merge("starts_at" => "2030-02-30T15:30:00-03:00"), event.merge("starts_at" => 1.day.ago.iso8601)
    ] }, search: results)

    reply = ask("research")
    assert_equal "claude-sonnet-5-6", @provider_request["model"]
    assert_equal "web_search", @provider_request["tools"].sole["name"]
    assert_equal 4, @provider_request["tools"].sole["max_uses"]
    assert_equal "Encarnación", @provider_request["tools"].sole.dig("user_location", "city")
    assert_equal "PY", @provider_request["tools"].sole.dig("user_location", "country")
    assert_equal "json_schema", @provider_request.dig("output_config", "format", "type")
    assert_equal({ kind: "event", data: event.merge("source_title" => "Agenda de la ciudad") }, reply[:proposals].sole)
    assert_match(/verificar/, reply[:answer])
    refute_includes reply[:answer], "cinco"
  end

  test "a search error or an absent source cannot turn a claim into a finding" do
    respond_with({ answer: "Concierto garantizado.", proposals: [] }, search: { type: "web_search_tool_result_error", error_code: "unavailable" })
    respond_with({ answer: "Concierto garantizado.", proposals: [] }, search: [])
    assert_match(/búsqueda/, assert_raises(Harness::Assistant::Error) { ask("research") }.message)
    reply = ask("research")
    assert_match(/fuentes/, reply[:answer])
    assert_empty reply[:proposals]
  end

  test "writing receives the selected event and the preceding messages without search or client tools" do
    data = { "title" => "Noche de guitarra", "source_url" => "https://agenda.example.org/guitarra",
      "description" => ("a" * 2500) + "Fin de la ficha" }
    history = [ Previous.new("¿Qué hay en enero?", "Agenda", "Dos conciertos", [ Proposal.new("event", data) ], {}) ]
    article = { "title" => "Guitarras en la plaza", "excerpt" => "Escuchá música.", "body" => "Un plan para enero.",
      "meta_description" => "Concierto en la Plaza de Armas de Encarnación." }
    respond_with({ answer: "Preparé el borrador.", proposals: [ article ] })

    reply = ask("writing", history:, reference: { "kind" => "event", "data" => data })
    assert_equal({ kind: "article", data: article }, reply[:proposals].sole)
    assert_nil @provider_request["tools"]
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

  test "a clarification can be answered without claiming a web search" do
    respond_with({ answer: "¿Para qué fecha?", proposals: [] })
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
    article = { title: "Título", excerpt: "Extracto", body: "Artículo", meta_description: "Resumen" }
    [ nil, "malformed", { answer: "", proposals: [] }, { answer: "Listo", proposals: [ article.merge(published: true) ] },
      { answer: "Listo", proposals: [ article.merge(meta_description: "a" * 161) ] } ].each do |payload|
      respond_with(payload)
      assert_raises(Harness::Assistant::Error) { ask("writing") }
    end
    respond_with({ answer: "Listo", proposals: [ article ] }, stop_reason: "max_tokens")
    assert_raises(Harness::Assistant::Error) { ask("writing") }
  end

  test "provider errors omit rejected credentials" do
    @http.post("/v1/messages") do
      [ 401, { "Content-Type" => "application/json" }, { type: "error", error: { message: "private-value" } }.to_json ]
    end
    error = assert_raises(Harness::Assistant::Error) { ask("writing") }
    assert_match(/clave/, error.message)
    refute_includes error.message, "private-value"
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

  private
    def ask(role, history: [], reference: {})
      Harness::Assistant.reply(Turn.new(role, "Mi bot", "Buscá en la web.", "Respondé en español.", history, reference))
    end
end
