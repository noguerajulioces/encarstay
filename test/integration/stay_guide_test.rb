require "test_helper"

class StayGuideTest < ActionDispatch::IntegrationTest
  setup do
    @home = properties(:lago)
    @url = stay_path(token: @home.guide_token)
    @home.stay_sections.create!(title_es: "Normas", title_pt: "Regras", body_es: "<script>Hola</script>", position: 2)
    @home.stay_sections.create!(title_es: "Salida", body_es: "Dejá las llaves", position: 1)
    @home.stay_sections.create!(title_es: "Borrador", body_es: "Secreto", published: false)
    properties(:bosque).stay_sections.create!(title_es: "Otra casa", body_es: "Privado")
    @home.book!(guest_name: "Ángela López", guest_email: "example@example.com", guests_count: 2,
      check_in: Date.current - 1, check_out: Date.current + 1).confirm!
  end

  test "the cellphone receives just the published sections, in order, without guest data or tracking" do
    get @url
    assert_response :success
    assert_equal "no-referrer", response.headers["Referrer-Policy"]
    assert_includes response.headers["Cache-Control"], "no-store"
    assert_select "details summary", text: /Normas/
    assert_operator response.body.index("Dejá las llaves"), :<, response.body.index("Normas")
    assert_includes response.body, "&lt;script&gt;Hola"
    [ "Privado", "Secreto", "Ángela", "example@example.com", @home.calendar_token, "plausible", "<script>Hola" ].each do |text|
      refute_includes response.body, text
    end
    get stay_path(token: @home.guide_token, locale: :pt)
    assert_select "details summary", text: /Regras/
    assert_includes response.body, "Dejá las llaves"
  end

  test "only current recommendations of this property are included" do
    place = GuideEntry.create!(kind: "attraction", title_es: "Plaza de prueba", published: true)
    past = GuideEntry.create!(kind: "event", title_es: "Evento vencido", starts_at: 2.days.ago, published: true)
    draft = GuideEntry.create!(kind: "attraction", title_es: "Local oculto", published: false)
    [ place, past, draft ].each { |entry| @home.property_recommendations.create!(guide_entry: entry) }
    get @url
    assert_select "a[href=?]", attraction_path(place)
    refute_includes response.body, "Evento vencido"
    refute_includes response.body, "Local oculto"
  end

  test "a phone with an older browser can still read the QR guide in its chosen language" do
    headers = { "User-Agent" => "Mozilla/5.0 (Linux; Android 10) AppleWebKit/537.36 Chrome/90.0.4430.91 Mobile Safari/537.36" }
    get stay_path(token: @home.guide_token, locale: :pt), headers: headers
    assert_response :success
    assert_select "details summary", text: /Regras/
    get root_path, headers: headers
    assert_response :not_acceptable
  end

  test "the TV has an embedded QR and no calendar or device credential in its markup" do
    get tv_path
    screen = Screen.pair!(property: @home, label: "Sala", code: Screen.sole.pairing_code)
    get tv_path
    assert_select "img.guide-code[src^='data:image/svg+xml;base64,']"
    assert_select "a[href=?]", @url
    refute_includes response.body, @home.calendar_token
    refute_includes response.body, screen.token_digest
    refute_includes response.body, "/admin/"
  end

  test "link rotation invalidates the previous QR without rotating the calendar, and inactive homes are private" do
    old = @home.calendar_token
    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    post admin_property_guide_link_path(@home)
    get @url
    assert_response :not_found
    assert_equal old, @home.reload.calendar_token
    get stay_path(token: @home.guide_token)
    assert_response :success
    @home.update!(active: false)
    get stay_path(token: @home.guide_token)
    assert_response :not_found
  end

  test "unsafe links are never allowed" do
    section = @home.stay_sections.first
    [ "javascript:alert(1)", "//example.com", "https://a@b.com", "http://example.org" ].each do |link|
      refute section.update(link_url: link)
    end
    assert section.update(link_url: "https://example.com")
  end
end
