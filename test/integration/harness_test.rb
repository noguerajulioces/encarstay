require "test_helper"
require "support/harness_provider"

class HarnessTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include HarnessProvider

  setup do
    travel_to Time.zone.local(2027, 1, 2, 10)
  end

  test "visitors sign in before opening their private workspace" do
    get "/harness"
    assert_redirected_to new_admin_session_path
    sign_in
    assert_redirected_to harness_root_path
    follow_redirect!
    assert_response :success
    assert_includes response.headers.fetch("Cache-Control"), "no-store"
    assert_select "meta[name=robots][content*=noindex]"
    assert_select "meta[name=turbo-cache-control][content=no-cache]"
    assert_select "nav[aria-label='Equipo'] a", /Agenda local/
    assert_select "nav[aria-label='Equipo'] a", /Redacción/
    assert_select "nav[aria-label='Equipo'] a", /SEO y GEO/
    assert_select "a[aria-keyshortcuts='Meta+K Control+K'][href=?]", harness_conversations_path
    assert_select "dialog[aria-label='Buscar chats']" do
      assert_select "input[type=search][aria-controls=chat-results]"
      assert_select "turbo-frame#chat-results[target=_top][aria-live=polite]"
    end
    get admin_root_path
    assert_select "a[href=?]", harness_root_path
    delete admin_session_path
    get harness_root_path
    assert_redirected_to new_admin_session_path
  end

  test "a host can set up bots and read history without a provider key" do
    sign_in
    get harness_root_path
    assert_select "button[type=submit][disabled]", /Enviar/
    assert_select "a[href=?]", new_harness_credential_path(bot: "research"), /Agregar clave/
    refute_includes response.body, "ANTHROPIC_API_KEY"
    assert_no_enqueued_jobs do
      post harness_turns_path, params: turn_params("research", "Buscá eventos")
      assert_response :unprocessable_entity
      assert_select "textarea[name=prompt]", text: "Buscá eventos"
    end
    assert_difference "Harness::Bot.count" do
      post harness_bots_path, params: { bot: { name: "Guía", role: "assistant", instructions: "Orientá a familias." } }
    end
    bot = users(:admin).harness_bots.sole
    follow_redirect!
    assert_select "input[name=bot][value=?]", bot.key
    patch harness_bot_path(bot), params: { bot: { name: "Guía familiar" } }
    assert_equal "Guía familiar", bot.reload.name
    assert_no_difference "Harness::Bot.count" do
      post harness_bots_path, params: { bot: { name: "Otro", role: "shell", instructions: "Publicá todo" } }
      assert_response :unprocessable_entity
    end
  end

  test "another host cannot see or control a private bot, conversation, reply or draft" do
    owner = User.create!(name: "Ana", email: "ana@example.org", password: "secret123", password_confirmation: "secret123")
    bot = owner.harness_bots.create!(name: "Cronista", role: "writing", instructions: "Escribí para familias.", **connection)
    chat = owner.harness_conversations.new
    turn = chat.ask!(bot:, prompt: "Itinerario privado", request_id: SecureRandom.uuid)
    turn.update!(status: :completed, answer: "Aquí está.")
    proposal = turn.proposals.create!(kind: "article", data: article)
    failed = chat.ask!(bot:, prompt: "Seguí", request_id: SecureRandom.uuid)
    failed.failed!
    sign_in
    get harness_root_path
    refute_includes response.body, bot.name
    get harness_conversations_path
    refute_includes response.body, chat.title
    assert_no_enqueued_jobs do
      assert_no_difference [ "Post.count", "Harness::Bot.count", "Harness::Turn.count", "Harness::Conversation.count" ] do
        get edit_harness_bot_path(bot)
        assert_response :not_found
        patch harness_bot_path(bot), params: { bot: { name: "Otro" } }
        assert_response :not_found
        delete harness_bot_path(bot)
        assert_response :not_found
        get harness_conversation_path(chat)
        assert_response :not_found
        get harness_turn_path(turn)
        assert_response :not_found
        post harness_turns_path, params: turn_params(bot.key, "Hola")
        assert_response :not_found
        post harness_turns_path, params: turn_params("writing", "Hola", conversation_id: chat.id)
        assert_response :not_found
        post harness_turns_path, params: turn_params("seo", "Otro", proposal_id: proposal.id)
        assert_response :not_found
        post retry_harness_turn_path(failed)
        assert_response :not_found
        post harness_proposal_draft_path(proposal)
        assert_response :not_found
        delete harness_conversation_path(chat)
        assert_response :not_found
      end
    end
    assert_equal "Cronista", bot.reload.name
    assert_predicate failed.reload, :failed?
  end

  test "permissions are fixed by the selected bot and history survives removing it" do
    sign_in
    bot = users(:admin).harness_bots.create!(name: "Guía", role: "assistant", instructions: "Usá frases breves.", **connection)
    respond_with({ answer: "<script>ejemplo()</script>" })
    ask(bot.key, "Hola", role: "research", post_id: posts(:borrador).id, reference: { kind: "article" })
    turn = Harness::Turn.sole
    assert_empty turn.reference
    assert_nil @provider_request["tools"]
    assert_includes @provider_request["messages"].to_json, bot.instructions
    refute_includes @provider_request["messages"].to_json, posts(:borrador).title_es
    assert_select ".reply script", count: 0
    assert_select ".reply-text", text: "<script>ejemplo()</script>"
    delete harness_bot_path(bot)
    get harness_conversation_path(turn.conversation)
    assert_select ".reply strong", text: "Guía"
    assert_select ".missing-bot", /elegí otro bot/
    assert_select "textarea[name=prompt]", count: 0
    assert_select "nav[aria-label=Equipo]", text: /Agenda local/
    delete harness_conversation_path(turn.conversation)
    get harness_turn_path(turn)
    assert_response :not_found
  end

  test "invalid, missing and overlapping requests do not create extra jobs" do
    sign_in
    connect_bots
    assert_no_enqueued_jobs do
      post harness_turns_path, params: { prompt: "Hola", request_id: SecureRandom.uuid }
      assert_response :bad_request
      post harness_turns_path, params: turn_params("research", "  ")
      assert_response :unprocessable_entity
      assert_select "[role=alert]", /Mensaje/
      post harness_turns_path, params: turn_params("writing", "Una nota", request_id: "incorrecto")
      assert_response :unprocessable_entity
      assert_select "textarea[name=prompt]", text: "Una nota"
      assert_empty Harness::Conversation.all
    end
    first = turn_params("writing", "Buscá ideas para una nota")
    assert_enqueued_jobs 1, only: Harness::ReplyJob do
      2.times { post harness_turns_path, params: first }
      chat = Harness::Conversation.sole
      assert_redirected_to harness_conversation_path(chat)
      post harness_turns_path, params: turn_params("research", "Otro pedido", conversation_id: chat.id)
      assert_response :unprocessable_entity
      assert_select "[role=alert]", /Esperá/
      assert_select "textarea[name=prompt]", text: "Otro pedido"
      assert_equal 1, chat.turns.count
    end
  end

  test "a failed request can be retried in its frame without losing the conversation" do
    sign_in
    connect_bots
    @http.post("/v1/messages") do
      [ 401, { "Content-Type" => "application/json" }, { type: "error", error: { message: "private-value" } }.to_json ]
    end
    perform_enqueued_jobs only: Harness::ReplyJob do
      post harness_turns_path, params: turn_params("writing", "Una guía de verano")
    end
    turn = Harness::Turn.sole
    get harness_turn_path(turn)
    assert_select "turbo-frame button", text: "Reintentar"
    assert_select "[role=alert]", /clave/
    refute_includes response.body, "private-value"
    assert_enqueued_jobs 1, only: Harness::ReplyJob do
      post retry_harness_turn_path(turn), as: :turbo_stream
      assert_turbo_stream action: :replace, target: turn
    end
    get harness_turn_path(turn)
    assert_select "[role=status]", /Consultando fuentes/
    respond_with({ answer: "Recuperado", proposals: [] })
    perform_enqueued_jobs only: Harness::ReplyJob
    get harness_turn_path(turn)
    assert_select ".reply-text", text: "Recuperado"
    assert_select "button", text: "Reintentar", count: 0
    assert_select "button[aria-label='Copiar respuesta']"
  end

  test "searchable material pickers keep the blank option, selected record and submitted IDs" do
    sign_in
    event = GuideEntry.events.create!(title_es: "Carnaval de Encarnación", starts_at: 1.day.from_now, published: true)
    GuideEntry.events.create!(title_es: "Ensayo", starts_at: 1.day.ago, published: true)
    GuideEntry.events.create!(title_es: "Evento privado", starts_at: 2.days.from_now, published: false)
    get harness_root_path(bot: "writing", event_id: event.id)
    assert_select "form[action=?]", harness_turns_path do
      assert_select "select#event_id[name=event_id]" do
        assert_select "option", count: 2
        assert_select "option[value='']", "Elegir evento"
        assert_select "option[selected][value=?]", event.id.to_s, text: "Carnaval de Encarnación"
      end
      assert_select "input[role=combobox][aria-controls=event_id_choices]:not([name])"
      assert_select "#event_id_choices[role=listbox]"
    end

    get harness_root_path(bot: "seo", post_id: posts(:borrador).id)
    assert_select "select#post_id[name=post_id]" do
      assert_select "option[value='']", "Revisar el sitio"
      assert_select "option[selected][value=?]", posts(:borrador).id.to_s, text: "Borrador · Artículo en borrador"
      assert_select "option[value=?]", posts(:verano).id.to_s, text: "Publicado · Verano en Encarnación"
    end
    assert_select "input[role=combobox][aria-controls=post_id_choices]:not([name])"
    assert_select "#post_id_choices[role=listbox]"
  end

  test "the chat says when a writer can search the web" do
    sign_in
    credential = Harness::Credential.create!(provider: "anthropic", name: "Editorial", api_key: "local-test")
    bot = Harness::Bot.team_for(users(:admin)).find { |candidate| candidate.role == "writing" }
    bot.update!(credential:, model_id: "claude-sonnet-5-6")
    get harness_root_path(bot: "writing")
    assert_select ".web-search", /Búsqueda web/
    bot.update!(model_id: "claude-otro-modelo")
    get harness_root_path(bot: "writing")
    assert_select ".web-search", false
  end

  test "SEO only edits the unchanged draft the host selected" do
    sign_in
    connect_bots
    draft = posts(:borrador)
    respond_with({ answer: "Aclaré el lugar.", proposals: [ metadata ] })
    ask("seo", "Revisá esta nota", post_id: draft.id)
    proposal = Harness::Proposal.sole
    assert_select "button", text: "Aplicar al borrador"
    draft.update!(excerpt_es: "Versión de la editora")
    get harness_turn_path(proposal.turn)
    assert_select "article fieldset" do
      assert_select "input[type=radio][value=original]"
      assert_select "input[type=radio][value=proposal][checked]"
      assert_select "[aria-label=Original]" do
        assert_select "dd", "Sin extracto"
        assert_select "dd", "Sin metadescripción"
      end
      assert_select "[aria-label=Propuesta]" do
        assert_select "dd", "Festival en Encarnación"
        assert_select "dd", "Cuándo y dónde escuchar música en la playa San José."
      end
    end
    refute_includes response.body, "Versión de la editora"
    post harness_proposal_draft_path(proposal), as: :turbo_stream
    assert_turbo_stream action: :replace, target: "actions_harness_proposal_#{proposal.id}"
    assert_includes response.body, "El borrador cambió"
    assert_equal "Versión de la editora", draft.reload.excerpt_es

    published = posts(:verano)
    respond_with({ answer: "Revisá la sugerencia.", proposals: [ metadata ] })
    ask("seo", "Revisá el artículo publicado", post_id: published.id)
    assert_select "button", text: "Aplicar al borrador", count: 0
    assert_select "a[href=?]", edit_admin_post_path(published)
    assert_no_changes -> { published.reload.excerpt_es } do
      post harness_proposal_draft_path(Harness::Proposal.last), params: { post_id: draft.id }
    end
    assert_equal "Versión de la editora", draft.reload.excerpt_es
  end

  test "a host can review an unsaved article and save both proposals as one draft" do
    sign_in
    connect_bots
    respond_with({ answer: "Preparé el artículo.", proposals: [ article ] })
    ask("writing", "Escribí sobre el festival.")
    original = Harness::Proposal.sole
    chat = original.turn.conversation
    respond_with({ answer: "Aclaré dónde es.", proposals: [ metadata ] })
    assert_no_difference "Post.count" do
      ask("seo", "Revisá la propuesta", conversation_id: chat.id, proposal_id: original.id, post_id: posts(:verano).id)
    end
    suggestion = chat.proposals.find_by!(kind: "seo")
    assert_select "button", text: "Guardar borrador con mejoras"
    assert_select "#harness_proposal_#{suggestion.id} [aria-label=Original]" do
      assert_select "dd", "Qué hacer en febrero"
      assert_select "dd", "La agenda de febrero."
    end
    assert_difference "Post.count", 1 do
      post harness_proposal_draft_path(suggestion), as: :turbo_stream
      [ original, suggestion ].each do |item|
        assert_turbo_stream action: :replace, target: "actions_harness_proposal_#{item.id}"
      end
      assert_turbo_stream action: :append, target: "post_id" do
        assert_select "option[value=?]", original.reload.record_id.to_s, text: "Borrador · Una noche de música"
      end
      post harness_proposal_draft_path(suggestion)
      post harness_proposal_draft_path(original)
    end
    draft = original.reload.record
    assert_equal draft, suggestion.reload.record
    assert_equal metadata[:excerpt], draft.excerpt_es
    assert_equal metadata[:meta_description], draft.meta_description_es
    assert_equal article[:body], draft.body_es.to_plain_text
    assert_not draft.published?
    delete harness_conversation_path(chat)
    assert Post.exists?(draft.id)
  end

  test "the local agenda groups proposals by Paraguay day and keeps each event's actions" do
    sign_in
    connect_bots
    url = "https://agenda.example.org/fin-de-semana"
    event = { area: "Encarnación", address: "Costanera", summary: "Música en vivo.", description: "Entrada libre.", source_url: url }
    respond_with({ answer: "Encontré tres eventos.", attractions: [], events: [
      event.merge(title: "Cierre", starts_at: "2027-02-13T21:00:00-03:00"),
      event.merge(title: "Apertura", starts_at: "2027-02-12T23:55:00-03:00"),
      event.merge(title: "Concierto", starts_at: "2027-02-13T00:05:00-03:00")
    ] }, search: [ { type: "web_search_result", url: url, title: "Agenda municipal", encrypted_content: "opaque" } ])
    ask("research", "¿Qué hay el fin de semana?")
    turn = Harness::Turn.sole
    assert_select ".source-note", /Comprobá la fecha y el lugar/
    assert_select "h2 time", count: 2 do |days|
      assert_equal %w[2027-02-12 2027-02-13], days.map { |day| day["datetime"] }
    end
    assert_select ".event-agenda h2 span", "1 evento"
    assert_select ".event-agenda h2 span", "2 eventos"
    assert_select "ol li article h3", count: 3 do |titles|
      assert_equal %w[Apertura Concierto Cierre], titles.map(&:text)
    end

    opening = turn.proposals.find { |proposal| proposal.data["title"] == "Apertura" }
    opening.update!(data: opening.data.merge("starts_at" => "2027-02-13T02:55:00Z"))
    get harness_turn_path(turn)
    assert_select "section[aria-labelledby]:has(h2 time[datetime='2027-02-12'])" do
      assert_select "li", count: 1
      assert_select "article#harness_proposal_#{opening.id}" do
        assert_select "time[datetime='2027-02-12T23:55:00-03:00']", "23:55"
        assert_select "a[href=?][rel='noopener noreferrer']", url, /Agenda municipal/
        assert_select "form[action=?] button", harness_proposal_draft_path(opening), "Guardar borrador"
        path = harness_conversation_path(turn.conversation, bot: "writing", proposal_id: opening.id, anchor: "harness_proposal_#{opening.id}")
        assert_select "a[href=?]", path, "Pasar a Redacción"
      end
    end
    assert_select "section[aria-labelledby]:has(h2 time[datetime='2027-02-13']) li article time", count: 2 do |times|
      assert_equal %w[00:05 21:00], times.map { |time| time.text.strip }
    end

    post harness_proposal_draft_path(opening), as: :turbo_stream
    assert_turbo_stream action: :replace, target: "actions_harness_proposal_#{opening.id}" do
      assert_select "a[href=?]", edit_admin_guide_entry_path(GuideEntry.events.sole), "Abrir borrador"
    end
  end

  test "a web result travels through writing and SEO before the host publishes" do
    sign_in
    connect_bots
    writer = users(:admin).harness_bots.create!(name: "Cronista", role: "writing", instructions: "Mencioná la fuente.", **connection)
    url = "https://agenda.example.org/festival"
    event = { title: "Festival del río", starts_at: "2027-02-12T19:00:00-03:00", area: "Encarnación", address: "Playa San José",
      summary: "Música en vivo.", description: "Un encuentro junto al Paraná.", source_url: url }
    respond_with({ answer: "Encontré un festival.", attractions: [], events: [ event ] }, search: [
      { type: "web_search_result", url: url, title: "Agenda municipal", encrypted_content: "opaque" }
    ])
    ask("research", "¿Qué hay en febrero?")
    research = Harness::Turn.sole
    assert_equal "web_search", @provider_request.fetch("tools").sole.fetch("name")
    assert_equal 4, @provider_request.fetch("tools").sole.fetch("max_uses")
    assert_select "article time", "12 de febrero de 2027 a las 19:00"
    assert_select "a[href=?]", url
    assert_select "a", /Pasar a Redacción/
    assert_equal 0, GuideEntry.events.count
    festival = research.proposals.sole
    assert_difference "GuideEntry.events.count", 1 do
      2.times { post harness_proposal_draft_path(festival) }
    end
    entry = GuideEntry.events.sole
    assert_not entry.published?
    assert_equal Time.zone.local(2027, 2, 12, 19), entry.starts_at
    follow_redirect!
    assert_select "a[href=?]", edit_admin_guide_entry_path(entry)
    get edit_admin_guide_entry_path(entry)
    assert_select ".host-heading", /Borrador/
    assert_select "a[href=?]", event_path(entry), count: 0
    get harness_conversation_path(research.conversation, bot: "writing", proposal_id: festival.id)
    assert_select "input[name=proposal_id][value=?]", festival.id.to_s
    assert_select "form.composer [role=combobox], form.composer select", count: 0
    custom_path = harness_conversation_path(research.conversation, bot: writer.key, proposal_id: festival.id,
      anchor: "harness_proposal_#{festival.id}")
    assert_select "a[href=?]", custom_path, text: /Cronista/
    get custom_path
    assert_select "input[name=bot][value=?]", writer.key
    assert_select "input[name=proposal_id][value=?]", festival.id.to_s
    assert_select "a[href=?][aria-label='Quitar selección']", harness_conversation_path(research.conversation, bot: writer.key)
    respond_with({ answer: "Te dejo un borrador.", proposals: [ article ] })
    ask(writer.key, "Escribí una nota", conversation_id: research.conversation_id, proposal_id: festival.id)
    assert_includes @provider_request.to_json, writer.instructions
    assert_includes @provider_request.to_json, "Festival del río"
    assert_includes @provider_request.to_json, url
    assert_equal "web_search", @provider_request["tools"].sole["name"]
    article_proposal = research.conversation.proposals.find_by!(kind: "article")
    assert_difference "Post.count", 1 do
      2.times { post harness_proposal_draft_path(article_proposal), params: { published: true, body_es: "Reemplazo" } }
    end
    draft = Post.find_by!(title_es: "Una noche de música")
    assert_equal "El festival llega a la playa.\n\nNos vemos allí.", draft.body_es.to_plain_text
    assert_not draft.published?
    follow_redirect!
    assert_select "a[href=?]", edit_admin_post_path(draft)
    respond_with({ answer: "Aclaré el lugar.", proposals: [ metadata ] })
    ask("seo", "Mejorá la descripción.", conversation_id: research.conversation_id, proposal_id: article_proposal.id)
    assert_includes @provider_request.to_json, "Una noche de música"
    assert_nil @provider_request["tools"]
    optimization = research.conversation.proposals.find_by!(kind: "seo")
    assert_no_difference "Post.count" do
      post harness_proposal_draft_path(optimization)
    end
    assert_equal "Festival en Encarnación", draft.reload.excerpt_es
    assert_equal "Cuándo y dónde escuchar música en la playa San José.", draft.meta_description_es
    assert_not draft.published?
    get edit_admin_post_path(draft)
    assert_response :success
    assert_select ".host-heading", /Borrador/
    assert_select "a[href=?]", post_path(draft), count: 0
    assert_select "input[name='post[meta_description_es]'][value=?]", draft.meta_description_es
    get event_path(entry)
    assert_response :not_found
    get post_path(draft)
    assert_response :not_found
    get sitemap_path
    refute_includes response.body, draft.slug
    refute_includes response.body, entry.slug
    get harness_conversation_path(research.conversation)
    assert_select "turbo-frame[id^=harness_turn_]", count: 3
    assert_select "a[href=?]", url
    entry.update!(published: true)
    draft.update!(published: true)
    get edit_admin_guide_entry_path(entry)
    assert_select "a[href=?]", event_path(entry), text: /Ver en el sitio/
    get edit_admin_post_path(draft)
    assert_select "a[href=?]", post_path(draft), text: /Ver en el sitio/
  end

  private
    def article
      { title: "Una noche de música", excerpt: "Qué hacer en febrero", body: "El festival llega a la playa.\n\nNos vemos allí.",
        meta_description: "La agenda de febrero.", sources: [] }
    end

    def metadata
      { excerpt: "Festival en Encarnación", meta_description: "Cuándo y dónde escuchar música en la playa San José." }
    end

    def sign_in(email = "admin@example.com")
      post admin_session_path, params: { email: email, password: "secret123" }
    end

    def connection
      credential = @credential ||= Harness::Credential.create!(name: "Equipo", provider: "anthropic", api_key: "test-only")
      { credential:, model_id: "claude-sonnet-5-6" }
    end

    def connect_bots
      Harness::Bot.team_for(users(:admin)).each { |bot| bot.update!(connection) }
    end

    def turn_params(bot, prompt, **options)
      route = Harness::Bot.team_for(users(:admin)).find { |member| member.key == bot }&.route_token
      { bot:, prompt:, expected_route: route, request_id: SecureRandom.uuid, **options }
    end

    def ask(bot, prompt, **options)
      perform_enqueued_jobs only: Harness::ReplyJob do
        post harness_turns_path, params: turn_params(bot, prompt, **options)
      end
      assert_redirected_to harness_conversation_path(Harness::Turn.last.conversation)
      follow_redirect!
      assert_response :success
      assert_equal "completed", Harness::Turn.last.status, Harness::Turn.last.error_message
    end
end
