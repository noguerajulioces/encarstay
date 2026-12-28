class TvsController < ActionController::Base
  before_action :identify_screen
  rate_limit to: 30, within: 5.minutes, only: :show, if: -> { !@screen }

  def show
    unless @screen
      @screen, secret = Screen.issue!
      cookies.permanent[:encar_tv] = { value: secret, httponly: true, secure: request.ssl?, same_site: :lax, path: "/tv" }
    end
    @screen.seen!
    render :show, layout: "tv"
  end

  def status
    @screen&.seen!
    render json: { clock: Time.current.strftime("%H:%M"), state: @screen&.connection_state || "reset", version: @screen&.display_version }
  end

  private
    def identify_screen
      no_store
      response.headers["X-Robots-Tag"] = "noindex, nofollow"
      response.headers["Referrer-Policy"] = "no-referrer"
      @screen = Screen.authenticate(cookies[:encar_tv])
    end
end
