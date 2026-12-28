class Admin::AirbnbCoversController < Admin::BaseController
  before_action :set_property
  rate_limit to: 10, within: 5.minutes, only: :create

  def show
    no_store
    response.headers["Referrer-Policy"] = "no-referrer"
    @screen = Screen.new(property: @property)
    @stay = Welcome.new("Valentina", Time.zone.parse(@property.departure_time) + 2.days, @property.welcome_locale, :sample, nil)
    I18n.with_locale(@stay.locale) { render "admin/airbnb_previews/tv", layout: false }
  end

  def create
    case AirbnbCover.new(@property).refresh
    when :updated
      flash[:notice] = "Portada actualizada. La TV la mostrará en su próxima revisión."
    when :unchanged
      flash[:notice] = "La TV ya tiene la portada actual de Airbnb."
    when :unavailable
      flash[:alert] = "Airbnb no devolvió una foto válida. Se conserva el fondo actual."
    else
      flash[:alert] = "Revisá que la propiedad esté activa, con un solo anuncio y el fondo automático seleccionado."
    end
    redirect_to admin_property_path(@property, anchor: "tv"), status: :see_other
  end

  private
    def set_property
      @property = Property.find_by!(slug: params[:property_id])
    end
end
