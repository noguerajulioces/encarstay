class Admin::AirbnbPreviewsController < Admin::BaseController
  before_action :local_only

  def show
    @trial = AirbnbPreview.current
    @result = @trial&.result&.to_sym
  end

  def tv
    @trial = AirbnbPreview.current
    return head :not_found unless @trial&.result == "matched"

    sample = Property.active.find_by!(slug: params[:guide].to_s)
    sample.name = @trial.title
    @screen = Screen.new(property: sample)
    @stay = Welcome.new(@trial.first_name, @trial.departure, "es", :airbnb, nil)
    render layout: false
  end

  def create
    @trial = AirbnbPreview.current
    return redirect_to admin_airbnb_preview_path, status: :see_other unless @trial

    @result = @trial.check_calendar(params[:ical_url])
    @trial = AirbnbPreview.current
    return redirect_to admin_airbnb_preview_path, status: :see_other if @result == :matched
    render :show, status: :unprocessable_content
  end

  def destroy
    AirbnbPreview.clear
    redirect_to admin_integrations_path, notice: "Se borró la prueba local.", status: :see_other
  end

  private
    def local_only
      no_store
      response.headers["Referrer-Policy"] = "no-referrer"
      head :not_found unless request.local? && (Rails.env.development? || Rails.env.test?)
    end
end
