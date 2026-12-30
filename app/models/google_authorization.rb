require "net/http"

# Offline access to one Google API. Each subclass names the only SCOPE it asks for.
class GoogleAuthorization
  class Error < StandardError; end

  def initialize(client_id: ENV["GOOGLE_CLIENT_ID"].presence || Rails.application.credentials.dig(:gmail, :client_id),
    client_secret: ENV["GOOGLE_CLIENT_SECRET"].presence || Rails.application.credentials.dig(:gmail, :client_secret), http: Net::HTTP)
    @client_id, @client_secret, @http = client_id, client_secret, http
  end

  def configured?
    @client_id.present? && @client_secret.present?
  end

  def consent_query(state:, redirect_uri:)
    URI.encode_www_form(client_id: @client_id, redirect_uri:, response_type: "code",
      scope:, state:, access_type: "offline", prompt: "consent select_account")
  end

  def exchange(code:, redirect_uri:)
    result = token(grant_type: "authorization_code", code:, redirect_uri:)
    raise Error unless result["scope"].to_s.split.include?(scope)
    result["refresh_token"].presence || raise(Error)
  end

  def access_token(refresh_token)
    token(grant_type: "refresh_token", refresh_token:)["access_token"].presence || raise(Error)
  end

  private
    def scope
      self.class::SCOPE
    end

    def token(**attributes)
      raise Error unless configured?
      form = URI.encode_www_form(attributes.merge(client_id: @client_id, client_secret: @client_secret))
      @http.start("oauth2.googleapis.com", 443, use_ssl: true, open_timeout: 5, read_timeout: 12) do |client|
        response = client.post("/token", form, "Content-Type" => "application/x-www-form-urlencoded")
        raise Error unless response.code == "200"
        JSON.parse(response.body)
      end
    rescue StandardError
      raise Error, "Google no autorizó el acceso.", cause: nil
    end
end
