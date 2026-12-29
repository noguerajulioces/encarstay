require "test_helper"
require "zlib"

class AdminUiarcTest < ActionDispatch::IntegrationTest
  test "sign-in returns admins to the gallery without accepting a destination from the request" do
    get admin_uiarc_path, params: { return_to: "https://example.test" }
    assert_redirected_to new_admin_session_path
    sign_in
    assert_redirected_to admin_uiarc_path
  end

  test "the gallery and every demo resource require an admin session" do
    [ admin_uiarc_path, preview_admin_uiarc_path, licenses_admin_uiarc_path,
      thumbnails_admin_uiarc_path(theme: "light"), thumbnails_admin_uiarc_path(theme: "dark") ].each do |path|
      get path
      assert_redirected_to new_admin_session_path
      assert_includes response.headers.fetch("Cache-Control"), "no-store"
    end
  end

  test "admins see the entire registry with matching thumbnails and current adaptations marked" do
    sign_in
    get admin_uiarc_path
    assert_private_response "text/html"
    assert_select "nav a[href=?][aria-current=page]", admin_uiarc_path, text: /Galería UIArc/
    assert_select 'script[type="module"][src*="/uiarc-"]', count: 1
    assert_select 'link[rel="stylesheet"][href*="/uiarc-"]', count: 1
    refute_match(%r{/uiarc-[^>]+\.js>}, response.headers["Link"].to_s)
    assert_select "article[data-slug][data-kind][data-group]", count: 139 do |cards|
      registry = JSON.parse(Rails.root.join("vendor/uiarc/registry.json").read)
      names = registry.fetch("items").filter_map { it.fetch("name") unless it.fetch("type") == "registry:item" }
      assert_equal names, cards.sort_by { Integer(it["data-position"]) }.map { it["data-slug"] }
      assert_equal names.size.times.to_a, cards.map { Integer(it["data-position"]) }.sort
    end
    assert_select "article[data-kind=ui]", count: 124
    assert_select "article[data-kind=block][data-group=blocks]", count: 15
    assert_select "article[data-area]", count: 51
    assert_select "article[data-slug]:not([data-area])", count: 88
    %w[
      date-range-picker confirm-morph combobox segmented-control timeline filter-toolbar file-dropzone
      bar-chart radio-cards onboarding-checklist comparison-table notification-center
    ].each do |slug|
      assert_select "article[data-slug=?][data-area] .uiarc-area", slug, "En la app"
    end
    assert_select "article[data-slug=command-palette][data-area=Chat]", /Buscá y elegí acciones/
    assert_select 'dialog template iframe[sandbox="allow-scripts"][referrerpolicy="no-referrer"]', count: 1
    assert_select "article button[aria-haspopup=dialog]", count: 139
    assert_select "article button[aria-pressed=false]", count: 139
    assert_select 'button[data-filter="unused"]', text: "Sin usar"
    assert_select 'button[data-filter="saved"]', text: /Guardados/
    assert_select 'button[data-action="uiarc#copyList"]', text: /Copiar lista/
    assert_select "iframe[srcdoc], script[src=?]", preview_admin_uiarc_path, count: 0
    refute response.body.include?("__EXAMPLE__")
  end

  test "the public site, chat and admin dashboard do not load gallery assets" do
    sign_in
    [ root_path, harness_root_path, admin_root_path ].each do |path|
      get path
      assert_response :success
      assert_select "a[href=?]", admin_uiarc_path, count: path == admin_root_path ? 1 : 0
      assert_select 'script[src*="/uiarc-"], link[href*="/uiarc-"]', count: 0
      refute_includes response.body, preview_admin_uiarc_path
      refute response.body.include?("__EXAMPLE__")
    end
  end

  test "the same isolated preview is delivered as plain text with or without gzip" do
    sign_in
    get preview_admin_uiarc_path, headers: { "Accept-Encoding" => "gzip, br" }
    assert_private_response "text/plain"
    assert_equal "gzip", response.headers["Content-Encoding"]
    assert_includes response.headers.fetch("Vary"), "Accept-Encoding"
    template = Zlib.gunzip(response.body)

    get preview_admin_uiarc_path, headers: { "Accept-Encoding" => "gzip;q=0, *" }
    assert_private_response "text/plain"
    assert_nil response.headers["Content-Encoding"]
    assert_equal "utf-8", response.charset.downcase
    assert_equal "nosniff", response.headers["X-Content-Type-Options"]
    assert template == response.body.b
    %w[ __EXAMPLE__ __THEME__ __CATEGORY__ ].each { |marker| assert template.include?(marker), marker }
    assert template.include?("default-src 'none'")
    assert template.include?("connect-src 'none'")
    assert template.include?("form-action 'none'")
    refute template.include?(users(:admin).email)
  end

  test "the preview cannot be requested as executable HTML" do
    sign_in
    get preview_admin_uiarc_path(format: :html)
    assert_response :not_acceptable
    get preview_admin_uiarc_path, headers: { "Accept" => "text/html" }
    assert_response :not_acceptable
  end

  test "licenses are readable inline and only the two bundled thumbnail sheets are served" do
    sign_in
    get licenses_admin_uiarc_path
    assert_private_response "text/plain"
    assert_match(/\Ainline/, response.headers.fetch("Content-Disposition"))
    assert_includes response.body, "Elia Kuratli"

    sheets = %w[ light dark ].map do |theme|
      get thumbnails_admin_uiarc_path(theme:)
      assert_private_response "image/webp"
      assert_equal "WEBP", response.body.byteslice(8, 4)
      response.body
    end
    refute sheets.first == sheets.last
    get thumbnails_admin_uiarc_path(theme: "licenses")
    assert_response :not_found
  end

  private
    def sign_in
      post admin_session_path, params: { email: users(:admin).email, password: "secret123" }
    end

    def assert_private_response(type)
      assert_response :success
      assert_equal type, response.media_type
      assert_includes response.headers.fetch("Cache-Control"), "no-store"
    end
end
