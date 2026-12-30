require "test_helper"

class SyncNotificationsTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Time.zone.local(2027, 1, 30, 9)
    @source = calendar_sources(:lago_airbnb)
    @source.update!(last_status: "error: private-detail", last_synced_at: 5.minutes.ago)
    sign_in
  end

  test "the panel is private, only on Resumen, and opening it does not persist any reads" do
    get admin_root_path
    assert_select "#sync_notifications details[data-workspace-target=menu]:not([open])"
    assert_select "#sync_notifications summary[aria-label='Avisos, 1 sin leer']"
    assert_select ".sync-list a[href=?]", admin_property_path(properties(:lago), anchor: "calendarios")
    assert_select ".sync-list", /Casa del Lago/
    assert_select ".sync-list time", "30/01/2027 08:55"
    keys = notification_keys
    get admin_root_path(avisos: "unread")
    assert_select ".sync-notices[open] .sync-dot", count: 1
    assert_empty users(:admin).reload.read_sync_notifications

    get admin_calendar_path
    assert_select "#sync_notifications", count: 0
    delete admin_session_path
    get admin_root_path, headers: frame_headers
    assert_redirected_to new_admin_session_path
    post admin_notification_read_path, params: { notifications: keys }
    assert_redirected_to new_admin_session_path
    delete admin_notification_read_path, params: { notifications: keys }
    assert_redirected_to new_admin_session_path
    assert_empty users(:admin).reload.read_sync_notifications
  end

  test "reads and unreads persist for the signed-in user only, with a filtered panel after saving" do
    other = User.create!(email: "other@example.test", name: "Marta", password: "secret123", password_confirmation: "secret123")
    get admin_root_path
    keys = notification_keys
    post admin_notification_read_path, params: { notifications: keys, avisos: "unread", user_id: other.id }, headers: frame_headers
    assert_redirected_to admin_root_path(avisos: "unread")
    follow_redirect!(headers: frame_headers)
    assert_select "#sync_notifications .sync-notices[open]"
    assert_select "nav a[aria-current]", "Sin leer"
    assert_select ".sync-empty", /Ya leíste todos/
    assert_select "#agenda", count: 0
    get admin_root_path
    assert_select ".sync-list button", "Marcar como no leído"
    assert_select ".sync-count", count: 0
    sign_in(other.email)
    get admin_root_path
    assert_select ".sync-count", "1"
    sign_in
    get admin_root_path
    assert_select ".sync-list input[name=_method][value=delete]"
    delete admin_notification_read_path, params: { notifications: notification_keys }
    follow_redirect!
    assert_select ".sync-notices[open] .sync-count", "1"
    assert_select ".sync-list button", "Marcar como leído"
  end

  test "only active calendar sources count and Gmail progress alone never causes an alert" do
    @source.update!(active: false)
    properties(:bosque).update!(active: false)
    properties(:bosque).calendar_sources.create!(name: "Old", ical_url: "https://example.test/old.ics", last_status: "error")
    get admin_root_path
    assert_select ".sync-empty", /Sin conexiones activas/
    assert_select ".sync-list", count: 0
    gmail = GmailConnection.create!(refresh_token: "dummy")
    get admin_root_path
    assert_select ".sync-empty", /importando/
    assert_select ".host-connect li", /Gmail.*Sincronizando/m
    gmail.update!(started_at: 1.minute.ago, synced_at: 2.hours.ago)
    get admin_root_path
    assert_select ".sync-empty", /importando/
    gmail.update!(started_at: nil, synced_at: 20.minutes.ago)
    assert_queries_match(/FROM "gmail_connections"/, count: 1) { get admin_root_path, headers: frame_headers }
    assert_select ".sync-empty", /al día/
    travel 1.second
    get admin_root_path
    assert_select ".sync-list li", count: 1, text: /Sincronización atrasada/
  end

  test "a new calendar gets its first import window but a reported error is immediate" do
    @source.update!(ical_url: "https://example.test/just-added.ics")
    get admin_root_path
    assert_select ".sync-count", count: 0
    assert_select ".sync-empty", /sincronizando/i
    travel 76.minutes
    get admin_root_path
    assert_select ".sync-count", "1"
    assert_select ".sync-list", /Calendario sin actualizar/

    @source.update!(ical_url: "https://example.test/replaced.ics")
    @source.update!(last_status: "error")
    get admin_root_path
    assert_select ".sync-count", "1"
    assert_select ".sync-list", /Falló la lectura del calendario/
  end

  test "the dashboard never writes on GET and repeated reads perform no update" do
    10.times do |number|
      properties(:bosque).calendar_sources.create!(ical_url: "https://example.test/#{number}.ics", last_status: "error")
    end
    assert_no_queries_match(/\A(?:DELETE|UPDATE|INSERT)/) { get admin_root_path }
    assert_select ".sync-list li", count: 11
    assert_select "summary[aria-label='Avisos, 11 sin leer'] .sync-count", "9+"
    keys = notification_keys(".sync-tools")
    post admin_notification_read_path, params: { notifications: keys }
    assert_no_queries_match(/UPDATE "users"/) do
      post admin_notification_read_path, params: { notifications: keys }
    end
    CalendarSource.update_all(last_status: "ok", last_synced_at: Time.current)
    get admin_root_path(avisos: "unread"), headers: frame_headers
    assert_select 'button[aria-label="Cerrar avisos"][autofocus]'
  end

  test "calendar delays, Gmail failures and income failures show safe descriptions with distinct links" do
    @source.update!(ical_url: "https://example.test/secret-feed.ics")
    @source.update!(last_status: "ok", last_synced_at: 75.minutes.ago)
    GmailConnection.create!(encrypted_refresh_token: "private-token", failed_at: Time.current, started_at: 5.minutes.ago,
      page_token: "private-page", income_failed_at: 1.minute.ago, income_synced_at: 3.hours.ago, mailbox: "private@box.test")
    get admin_root_path
    assert_select ".sync-count", "2"
    assert_select ".sync-list li", /Falló la lectura de correos/
    assert_select ".sync-list", /Sin lecturas completas/
    assert_select ".sync-list a[href=?][data-turbo-frame=_top]", admin_integrations_path
    assert_select ".sync-list li", /Falló la importación de ingresos/
    assert_select ".sync-list time", "30/01/2027 06:00"
    assert_select ".sync-list a[href=?][data-turbo-frame=_top]", admin_income_path
    travel 1.second
    get admin_root_path
    assert_select ".sync-count", "3"
    assert_select ".sync-list li", /Calendario sin actualizar/
    @source.update!(last_status: "error: private-detail")
    get admin_root_path
    assert_select ".sync-list li", /Falló la lectura del calendario/
    refute_match(/private-detail|private-page|secret-feed|private@box|private-token/, response.body)
  end

  test "opening the filtered panel loads all the calendar issues in two queries" do
    properties(:bosque).calendar_sources.create!(ical_url: "https://example.test/new.ics", last_status: "error")
    assert_queries_match(/FROM "(?:properties|calendar_sources)"/, count: 2) do
      get admin_root_path(avisos: "unread"), headers: frame_headers
    end
    assert_select ".sync-list li", count: 2
    assert_select ".sync-list a[href=?]", admin_property_path(properties(:bosque), anchor: "calendarios")
  end

  test "a retry stays read until a complete sync or a change of problem" do
    gmail = GmailConnection.create!(refresh_token: "dummy", failed_at: Time.current, income_failed_at: Time.current)
    get admin_root_path
    original = notification_keys(".sync-tools")
    assert_equal 3, original.size
    post admin_notification_read_path, params: { notifications: original }
    @source.update!(last_status: "error: retry")
    gmail.update!(failed_at: 2.minutes.from_now, income_failed_at: 3.minutes.from_now)
    get admin_root_path
    assert_select ".sync-list button", count: 3, text: "Marcar como no leído"
    @source.update!(last_status: "ok", last_synced_at: Time.current)
    gmail.update!(failed_at: nil, synced_at: Time.current, income_failed_at: nil, income_synced_at: Time.current)
    get admin_root_path
    assert_select ".sync-empty", /al día/
    @source.update!(last_status: "error")
    gmail.update!(failed_at: Time.current, income_failed_at: Time.current)
    post admin_notification_read_path, params: { notifications: original }
    follow_redirect!
    assert_select ".sync-count", "3"
    post admin_notification_read_path, params: { notifications: notification_keys(".sync-tools") }
    assert_equal 3, users(:admin).reload.read_sync_notifications.size
    gmail.update!(failed_at: nil)
    travel 21.minutes
    get admin_root_path(avisos: "unread")
    assert_select ".sync-list li", count: 1, text: /Sincronización atrasada/
  end

  test "a different feed has its own first failure even before either feed succeeds" do
    @source.update!(ical_url: "https://example.test/first-private-feed.ics")
    @source.update!(last_status: "error")
    get admin_root_path
    keys = notification_keys
    post admin_notification_read_path, params: { notifications: keys }
    @source.update!(last_status: "error: retry")
    get admin_root_path
    assert_select ".sync-count", count: 0

    @source.update!(ical_url: "https://example.test/replacement-private-feed.ics")
    @source.update!(last_status: "error")
    post admin_notification_read_path, params: { notifications: keys }
    follow_redirect!
    assert_select ".sync-count", "1"
    refute_equal keys, notification_keys
    refute_includes response.body, "private-feed"
    refute_includes users(:admin).reload.read_sync_notifications.join, "private-feed"
  end

  test "an old bulk form can only mark the keys that are still displayed and rejects arbitrary input" do
    GmailConnection.create!(refresh_token: "dummy", failed_at: Time.current)
    get admin_root_path
    old = notification_keys(".sync-tools")
    assert_equal 2, old.size
    @source.update!(active: false)
    properties(:bosque).calendar_sources.create!(ical_url: "https://example.test/new.ics", last_status: "error")
    twice = { notifications: old + old + [ "invented" ] }
    2.times { post admin_notification_read_path, params: twice }
    get admin_root_path(avisos: "unread")
    assert_select ".sync-list li", count: 1, text: /Cabaña del Bosque/
    get admin_root_path
    assert_select ".sync-list li", count: 2
    assert_equal 1, users(:admin).reload.read_sync_notifications.size
    post admin_notification_read_path, params: { notifications: "all" }
    assert_response :bad_request
  end

  private
    def sign_in(email = "admin@example.com")
      post admin_session_path, params: { email:, password: "secret123" }
      assert_redirected_to admin_root_path
    end

    def frame_headers
      { "Turbo-Frame" => "sync_notifications" }
    end

    def notification_keys(container = ".sync-list")
      css_select("#{container} input[name='notifications[]']").pluck("value")
    end
end
