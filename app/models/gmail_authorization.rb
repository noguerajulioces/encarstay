require "net/http"

class GmailAuthorization
  SCOPE = "https://www.googleapis.com/auth/gmail.readonly"
  class Error < StandardError; end

  def initialize(client_id: ENV["GOOGLE_CLIENT_ID"] || Rails.application.credentials.dig(:gmail, :client_id),
    client_secret: ENV["GOOGLE_CLIENT_SECRET"] || Rails.application.credentials.dig(:gmail, :client_secret), http: Net::HTTP)
    @client_id, @client_secret, @http = client_id, client_secret, http
  end

  def configured?
    @client_id.present? && @client_secret.present?
  end

  def consent_url(state:, redirect_uri:)
    query = URI.encode_www_form(client_id: @client_id, redirect_uri:, response_type: "code",
      scope: SCOPE, state:, access_type: "offline", prompt: "consent select_account")
    "https://accounts.google.com/o/oauth2/v2/auth?#{query}"
  end

  def exchange(code:, redirect_uri:)
    result = token(grant_type: "authorization_code", code:, redirect_uri:)
    raise Error unless result["scope"].to_s.split.include?(SCOPE)
    result["refresh_token"].presence || raise(Error)
  end

  def access_token(refresh_token)
    token(grant_type: "refresh_token", refresh_token:)["access_token"].presence || raise(Error)
  end

  private
    def token(**attributes)
      raise Error unless configured?
      form = URI.encode_www_form(attributes.merge(client_id: @client_id, client_secret: @client_secret))
      @http.start("oauth2.googleapis.com", 443, use_ssl: true, open_timeout: 5, read_timeout: 12) do |client|
        response = client.post("/token", form, "Content-Type" => "application/x-www-form-urlencoded")
        raise Error unless response.code == "200"
        JSON.parse(response.body)
      end
    rescue StandardError
      raise Error, "No se pudo autorizar Gmail.", cause: nil
    end
end
