class Admin::GmailConnectionsController < Admin::BaseController
  def create
    auth = GmailAuthorization.new
    unless auth.configured? && !GmailConnection.exists?
      return redirect_to admin_integrations_path, alert: "Comprobá la configuración de Gmail."
    end

    state = SecureRandom.urlsafe_base64(32)
    session[:gmail_auth] = { "state" => state, "expires" => 10.minutes.from_now.to_i }
    query = auth.consent_query(state:, redirect_uri: admin_gmail_callback_url)
    consent = URI::HTTPS.build(host: "accounts.google.com", path: "/o/oauth2/v2/auth", query:)
    redirect_to consent.to_s, allow_other_host: true, status: :see_other
  end

  def callback
    state = session.delete(:gmail_auth)
    unless state && state["expires"] > Time.current.to_i && params[:code].present? &&
        ActiveSupport::SecurityUtils.secure_compare(state["state"], params[:state].to_s)
      return redirect_to admin_integrations_path, alert: "No se autorizó la conexión. Volvé a intentarlo."
    end

    token = GmailAuthorization.new.exchange(code: params[:code], redirect_uri: admin_gmail_callback_url)
    GmailConnection.create!(refresh_token: token)
    SyncAirbnbEmailsJob.perform_later
    SyncAirbnbIncomeJob.perform_later
    redirect_to admin_integrations_path, notice: "Gmail conectado. La primera importación está en curso."
  rescue GmailAuthorization::Error, ActiveRecord::RecordNotUnique
    redirect_to admin_integrations_path, alert: "No se pudo conectar Gmail. Revisá los permisos y la cuenta activa."
  end

  def destroy
    GmailConnection.first&.disconnect!
    redirect_to admin_integrations_path, notice: "Eliminamos la conexión local. Podés revocar el permiso en tu cuenta de Google."
  end
end
