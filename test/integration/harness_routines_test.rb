require "test_helper"
require "support/harness_routines"

class HarnessRoutinesTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include HarnessRoutines

  setup do
    travel_to Time.zone.local(2026, 12, 29, 10)
    @admin = users(:admin)
    post admin_session_path, params: { email: @admin.email, password: "secret123" }
  end

  test "a host creates, edits, pauses and deletes a task" do
    get harness_routines_path
    assert_select ".studio-empty a[href=?]", new_harness_routine_path, /Nueva tarea/
    connected_bot
    get new_harness_routine_path
    assert_select "input[type=radio][name='routine[bot]']", count: 3
    assert_select "input[type=checkbox][name='routine[days][]'][value='1']"

    fields = { name: "Agenda", bot: "research", prompt: "Buscá eventos.", days: [ "", "2", "5" ], hour: "9" }
    assert_difference("Harness::Routine.count", 1) { post harness_routines_path, params: { routine: fields } }
    task = @admin.harness_routines.sole
    follow_redirect!
    assert_select "[role=status]", /viernes 1 de enero a las 09:00/
    assert_select "a[href=?]", edit_harness_routine_path(task), /Agenda.*Agenda local · Martes y viernes a las 09:00 · Próxima: 1 de enero/m
    assert_select "[role=switch][aria-checked=true]"

    patch harness_routine_path(task), params: { routine: fields.merge(name: "Agenda diaria", days: (1..7).to_a) }
    follow_redirect!
    assert_select "a", /Agenda diaria.*Todos los días a las 09:00/m
    post harness_routine_pause_path(task)
    follow_redirect!
    assert_select ".v2-badge", "En pausa"
    assert_select "[role=switch][aria-checked=false]"
    delete harness_routine_pause_path(task)
    assert_not task.reload.paused?
    delete harness_routine_path(task)
    assert_redirected_to harness_routines_path
    assert_empty Harness::Routine.all
  end

  test "an incomplete form says what is missing and keeps what was typed" do
    connected_bot
    assert_no_difference "Harness::Routine.count" do
      post harness_routines_path, params: { routine: { name: "", bot: "writing", prompt: "Escribí", days: [ "" ], hour: "7" } }
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert] li", /Nombre/
    assert_select "[role=alert] li", /no tiene clave/
    assert_select "[role=alert] li", /Días/
    assert_select "textarea", "Escribí"
    assert_select "input[type=radio][value=writing][checked]"
  end

  test "each row explains what happened and what to do" do
    task = routine
    task.run_now!
    get harness_routines_path
    assert_select ".v2-badge", /Trabajando/
    assert_select "[data-harness-target=pending][data-url=?]", harness_routine_path(task)

    task.last_turn.update!(status: :failed, error_message: "Llegaste al límite del proveedor.")
    get harness_routine_path(task)
    assert_select "turbo-frame .v2-badge", "Falló"
    assert_select ".row-alert", /Llegaste al límite/
    assert_enqueued_jobs(1, only: Harness::ReplyJob) { 2.times { post harness_routine_run_path(task) } }
    task.last_turn.completed!

    deliver(task, event_data, event_data(title: "Feria"))
    get harness_routines_path
    assert_select "a[href=?]", harness_inbox_path, /2 borradores/
    assert_select "nav a[href=?] .work-count", harness_inbox_path, "2"
    deliver(task)
    get harness_routines_path
    assert_select "small", /sin borradores nuevos/

    @credential.revoke!
    get harness_routines_path
    assert_select ".v2-badge", "Sin clave"
    assert_select "a[href=?]", edit_harness_bot_configuration_path("research"), "Configurar"
  end

  test "the monthly limit holds tasks and can be raised" do
    routine
    @admin.harness_usages.create!(model_id: "x", cost_micros: 10_000_000)
    get harness_routines_path
    assert_select ".page-note", /Llegaste al tope de US\$ 10,00/
    assert_select ".v2-badge", "Frenada"
    patch harness_budget_path, params: { budget: { limit: "-1" } }
    assert_response :unprocessable_entity
    patch harness_budget_path, params: { budget: { limit: "25" } }
    follow_redirect!
    assert_select ".page-note", count: 0
    assert_select ".team-progress", /US\$ 10,00 de US\$ 25,00/
  end

  test "the inbox publishes, moves to the editor, discards and restores" do
    get harness_inbox_path
    assert_select ".studio-empty", /Revisaste todo/
    task = routine
    festival, fair, concert = deliver(task, event_data, event_data(title: "Feria", starts_at: "2027-01-08T19:00:00-03:00"),
      event_data(title: "Concierto", starts_at: "2027-01-09T20:00:00-03:00")).proposals.to_a
    get harness_inbox_path
    assert_select ".inbox-item", count: 3
    assert_select ".inbox-item a[href=?][rel='noopener noreferrer']", festival.data["source_url"], count: 3
    get harness_inbox_path(kind: "article")
    assert_select ".studio-empty", /3 borradores de otros tipos/

    post harness_proposal_publication_path(festival)
    follow_redirect!
    assert_select "[role=status]", /Publicaste «Festival del río»/
    assert_predicate GuideEntry.events.sole, :published?
    post harness_proposal_draft_path(fair, open: true)
    entry = GuideEntry.find_by!(title_es: "Feria")
    assert_redirected_to edit_admin_guide_entry_path(entry)
    follow_redirect!
    assert_select "a[href=?]", entry.source_url, /Abrir la fuente/
    assert_not entry.published?

    post harness_proposal_dismissal_path(concert)
    follow_redirect!
    assert_select "form[action=?] button", harness_proposal_dismissal_path(concert), "Deshacer"
    delete harness_proposal_dismissal_path(concert)
    follow_redirect!
    assert_select ".inbox-item", count: 1
  end

  test "past and possibly repeated events are marked before anyone publishes them" do
    task = routine
    deliver(task, event_data).proposals.sole.publish!
    repeated = deliver(task, event_data(title: "Gran festival")).proposals.sole
    get harness_inbox_path
    assert_select ".inbox-item .v2-badge", "Posible duplicado"
    assert_select ".inbox-item .page-note", /Festival del río.*ya está publicado/m
    assert_select "button", "Publicar igual"
    travel_to Time.zone.local(2027, 3, 1)
    post admin_session_path, params: { email: @admin.email, password: "secret123" }
    get harness_inbox_path
    assert_select ".inbox-item .v2-badge", "Ya pasó"
    assert_select "form[action=?]", harness_proposal_publication_path(repeated), count: 0
    post harness_proposal_publication_path(repeated)
    follow_redirect!
    assert_select "[role=alert]", /ya empezó/
  end

  test "a proposed place is reviewed, filtered and published from the inbox" do
    GuideEntry.attractions.create!(title_es: "Molino", published: true)
    deliver(routine, attraction_data, kind: "attraction")
    proposal = deliver(routine, attraction_data(title: "Parque Manantial"), kind: "attraction").proposals.sole
    get harness_inbox_path(kind: "attraction")
    assert_select ".inbox-item", count: 2
    assert_select "summary", /Molino de Hohenau.*Lugar · Hohenau.*Posible duplicado/m
    assert_select ".page-note", /«Molino».*ya está publicado/
    assert_select "##{ActionView::RecordIdentifier.dom_id(proposal)}" do
      assert_select "a[href='https://turismo.example.org/molino'][rel~=noopener]", /Turismo de Itapúa/
      assert_select ".source-note", /ubicación, los horarios y los precios/
      assert_select "button", "Publicar lugar"
    end
    post harness_proposal_publication_path(proposal)
    entry = GuideEntry.attractions.find_by!(title_es: "Parque Manantial")
    get attraction_path(entry)
    assert_response :success
    assert_select "h1", "Parque Manantial"
  end

  test "each fact in a note is shown with its link, and the ones without a source stand out" do
    sources = [ { "fact" => "El colectivo sale cada hora.", "url" => "https://transporte.example.org/ruta-6", "title" => "Horarios" },
      { "fact" => "La entrada cuesta 20.000 guaraníes." } ]
    turn = deliver(routine("writing"), article_data(sources:))
    [ harness_inbox_path, harness_conversation_path(turn.conversation) ].each do |page|
      get page
      assert_select ".note-sources li", count: 2
      assert_select ".note-sources li", /El colectivo sale cada hora/ do
        assert_select "a[href='https://transporte.example.org/ruta-6'][rel~=noopener]", /Horarios/
      end
      assert_select ".note-sources li", /20.000 guaraníes.*Sin fuente comprobada/m
    end

    post harness_proposal_draft_path(turn.proposals.sole, open: true)
    follow_redirect!
    assert_select "h2", "Fuentes de la nota"
    assert_select "a[href='https://transporte.example.org/ruta-6']"
    get edit_admin_post_path(posts(:verano))
    assert_select "h2", text: "Fuentes de la nota", count: 0
  end

  test "a note without web sources asks for a check" do
    deliver(routine("writing"), article_data)
    get harness_inbox_path
    assert_select ".note-sources", false
    assert_select ".source-note", /sin fuentes de la web/
  end

  test "another host's tasks, drafts and spending stay private" do
    other = User.create!(name: "Ana", email: "ana@example.org", password: "secret123", password_confirmation: "secret123")
    task = routine(user: other, name: "Tarea ajena")
    proposal = deliver(task, event_data).proposals.sole
    [ harness_routines_path, harness_inbox_path ].each do |path|
      get path
      refute_match(/Tarea ajena|Festival del río/, response.body)
    end
    get edit_harness_routine_path(task)
    assert_response :not_found
    post harness_routine_run_path(task)
    assert_response :not_found
    post harness_routine_pause_path(task)
    assert_response :not_found
    delete harness_routine_path(task)
    assert_response :not_found
    post harness_proposal_publication_path(proposal)
    assert_response :not_found
    post harness_proposal_dismissal_path(proposal)
    assert_response :not_found
    assert_empty GuideEntry.events
  end

  test "task runs do not crowd the chat list but stay in the history" do
    deliver(routine)
    get harness_conversations_path
    assert_select "nav[aria-label=Historial] a", text: "Eventos de la semana", count: 0
    assert_select "main", /Eventos de la semana/
  end
end
