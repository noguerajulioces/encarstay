class Harness::SearchConsoleConnectionsController < Harness::BaseController
  def create
    unless authorization.configured?
      return redirect_to sources_path, alert: "Falta configurar Google en el servidor.", status: :see_other
    end

    state = SecureRandom.urlsafe_base64(32)
    session[:search_console_auth] = { "state" => state, "expires" => 10.minutes.from_now.to_i }
    consent = URI("https://accounts.google.com/o/oauth2/v2/auth")
    consent.query = authorization.consent_query(state:, redirect_uri: harness_search_console_callback_url)
    redirect_to consent.to_s, allow_other_host: true, status: :see_other
  end

  def callback
    unless authorized?(session.delete(:search_console_auth))
      return redirect_to sources_path, alert: "No se autorizó la conexión. Volvé a intentarlo."
    end

    token = authorization.exchange(code: params[:code], redirect_uri: harness_search_console_callback_url)
    Harness::MetricSource.connect!("search_console", secret: token)
    redirect_to sources_path, notice: "Search Console conectado. SEO ya puede usar las búsquedas de Google."
  rescue Harness::Metrics::Error => error
    redirect_to sources_path, alert: error.message
  rescue GoogleAuthorization::Error, ActiveRecord::RecordNotUnique
    redirect_to sources_path, alert: "No se pudo conectar Search Console. Revisá los permisos y la cuenta de Google."
  end

  def destroy
    Harness::MetricSource.where(name: "search_console").destroy_all
    redirect_to sources_path, notice: "Desconectaste Search Console. Podés revocar el permiso en tu cuenta de Google.", status: :see_other
  end

  private
    def authorization
      @authorization ||= Harness::SearchConsole::Authorization.new
    end

    def authorized?(request)
      request && request["expires"] > Time.current.to_i && params[:code].present? &&
        ActiveSupport::SecurityUtils.secure_compare(request["state"], params[:state].to_s)
    end

    def sources_path
      harness_credentials_path(anchor: "mediciones")
    end
end
