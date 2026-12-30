require "test_helper"

class PwaTest < ActionDispatch::IntegrationTest
  test "the TV icon always opens the pairing or welcome page without credentials in the URL" do
    get tv_path
    assert_select "link[rel=manifest][href='/tv.webmanifest']"
    get "/tv.webmanifest"
    assert_response :success
    manifest = JSON.parse(response.body)
    assert_equal tv_path, manifest["start_url"]
    assert_equal tv_path, manifest["id"]
    assert_equal "fullscreen", manifest["display"]
  end

  test "the admin icon opens the panel, not the public site" do
    get "/admin.webmanifest"
    assert_response :success
    manifest = JSON.parse(response.body)
    assert_equal admin_root_path, manifest["start_url"]
    assert_equal admin_root_path, manifest["id"]
    assert_equal "/", manifest["scope"], "bots live in /harness, outside /admin"
    assert_equal "standalone", manifest["display"]
  end

  test "sign-in, the panel and the bots install the admin app" do
    get new_admin_session_path
    assert_select "link[rel=manifest][href='/admin.webmanifest']", 1

    post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    [ admin_root_path, harness_root_path ].each do |path|
      get path
      assert_response :success
      assert_select "link[rel=manifest][href='/admin.webmanifest']", 1
    end
  end

  test "layout advertises the web app manifest" do
    get root_path

    assert_response :success
    assert_select "link[rel=manifest][href='#{pwa_manifest_path(format: :json)}']"
    assert_select "meta[name=theme-color][content='#fafafa']"
    assert_select "meta[name=apple-mobile-web-app-capable][content=yes]"
  end

  test "manifest contains installable app metadata and icons" do
    get pwa_manifest_path(format: :json)

    assert_response :success
    assert_equal "application/json", response.media_type

    manifest = JSON.parse(response.body)
    assert_equal "Encar Stays", manifest["name"]
    assert_equal "standalone", manifest["display"]
    assert_equal "/", manifest["start_url"]
    assert_equal %w[ 192x192 512x512 ], manifest["icons"].pluck("sizes")
  end

  test "service worker provides an offline fallback without caching pages" do
    get pwa_service_worker_path(format: :js)

    assert_response :success
    assert_includes %w[ application/javascript text/javascript ], response.media_type
    assert_includes response.body, 'caches.match("/offline.html")'
    assert_includes response.body, 'request.mode === "navigate"'
    assert_no_match(/cache\.put\(request.*navigate/m, response.body)
  end

  test "offline page is available" do
    get "/offline.html"

    assert_response :success
    assert_includes response.body.force_encoding(Encoding::UTF_8), "Parece que te quedaste sin señal"
  end
end
