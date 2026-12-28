require "test_helper"

class GmailAuthorizationTest < ActiveSupport::TestCase
  class FakeGoogle
    attr_accessor :response
    attr_reader :params

    def start(host, port, **options)
      raise unless host == "oauth2.googleapis.com" && port == 443 && options[:use_ssl]
      yield self
    end

    def post(path, form, _headers)
      raise unless path == "/token"
      @params = URI.decode_www_form(form).to_h
      Struct.new(:code, :body).new("200", response.to_json)
    end
  end

  setup do
    @google = FakeGoogle.new
    @oauth = GmailAuthorization.new(client_id: "client", client_secret: "private-value", http: @google)
    @callback = "https://example.org/admin/gmail/callback"
  end

  test "offline access requests read only permission and sends the secret only on token exchange" do
    uri = URI(@oauth.consent_url(state: "nonce", redirect_uri: @callback))
    assert_equal "accounts.google.com", uri.host
    params = URI.decode_www_form(uri.query).to_h
    assert_equal "offline", params["access_type"]
    assert_equal "https://www.googleapis.com/auth/gmail.readonly", params["scope"]
    assert_equal @callback, params["redirect_uri"]
    assert_equal "nonce", params["state"]
    assert_not_includes uri.to_s, "private-value"
    @google.response = { scope: params["scope"], refresh_token: "renew" }
    assert_equal "renew", @oauth.exchange(code: "once", redirect_uri: @callback)
    assert_equal "private-value", @google.params["client_secret"]
    @google.response = { access_token: "short" }
    assert_equal "short", @oauth.access_token("renew")
    assert_equal "refresh_token", @google.params["grant_type"]
  end

  test "incomplete grants cannot connect a mailbox" do
    @google.response = { scope: "openid", refresh_token: "test" }
    assert_raises(GmailAuthorization::Error) { @oauth.exchange(code: "once", redirect_uri: @callback) }
  end
end
