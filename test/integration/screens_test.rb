require "test_helper"

class ScreensTest < ActionDispatch::IntegrationTest
  setup do
    @admin = open_session
    @admin.post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    @property = properties(:lago)
  end

  test "an older TV can pair once, survive a reload, receive a refresh and lose access immediately" do
    get tv_path, headers: { "User-Agent" => "Mozilla/5.0 Chrome/63.0.0.0 Safari/537.36" }
    assert_response :success
    assert_select "[data-pairing-code]", 1
    assert_includes response.headers["Cache-Control"], "no-store"
    assert_includes response.headers["Set-Cookie"].to_s.downcase, "httponly"
    code = Screen.sole.pairing_code
    get tv_status_path
    assert_equal "waiting", response.parsed_body["state"]
    @admin.post admin_screens_path, params: { code: code, property_id: @property.id, label: "Sala" }
    assert_equal "Sala", Screen.sole.label
    assert_nil Screen.sole.pairing_code
    get tv_path
    assert_select "[data-pairing-code]", 0
    assert_includes response.body, @property.name
    get tv_status_path
    assert_equal "paired", response.parsed_body["state"]
    version = response.parsed_body.fetch("version")
    assert_predicate Screen.sole, :online?
    @admin.patch admin_screen_path(Screen.sole), params: { label: "Comedor" }
    assert_equal "Comedor", Screen.sole.label
    @admin.post admin_screen_refresh_path(Screen.sole)
    get tv_status_path
    assert_not_equal version, response.parsed_body["version"]
    @admin.get admin_screens_path
    assert_includes @admin.response.body, "Comedor"
    assert_includes @admin.response.body, "En línea"
    @admin.get admin_screen_path(Screen.sole)
    assert_includes @admin.response.body, @property.name
    @admin.delete admin_screen_path(Screen.sole)
    get tv_status_path
    assert_equal "reset", response.parsed_body["state"]
    get tv_path
    assert_select "[data-pairing-code]", 1
    refute_includes response.body, @property.name
  end

  test "public visitors cannot list, claim or preview a device" do
    get tv_path
    screen = Screen.sole
    post admin_screens_path, params: { code: screen.pairing_code, property_id: @property.id, label: "Intruso" }
    assert_redirected_to new_admin_session_path
    get admin_screens_path
    assert_redirected_to new_admin_session_path
    get admin_screen_path(screen)
    assert_redirected_to new_admin_session_path
    assert_nil screen.reload.property
    other = open_session
    other.get tv_status_path
    assert_equal "reset", other.response.parsed_body["state"]
  end

  test "the same TV doesn't multiply codes and an expired code cannot be claimed" do
    2.times { get tv_path }
    code = Screen.sole.pairing_code
    travel 11.minutes
    @admin.post admin_screens_path, params: { code:, property_id: @property.id, label: "Sala" }
    assert_empty Screen.paired
    get tv_status_path
    assert_equal "reset", response.parsed_body["state"]
  end
end
