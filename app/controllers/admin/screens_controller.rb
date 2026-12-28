class Admin::ScreensController < Admin::BaseController
  before_action :load_screen, only: %i[ show update destroy ]
  rate_limit to: 15, within: 5.minutes, only: :create

  def index
    @properties = Property.active.alphabetically
    @screens = Screen.paired.includes(:property).order(:label)
  end

  def create
    property = Property.active.find(params[:property_id])
    Screen.pair!(code: params[:code].to_s.delete(" "), property:, label: params[:label].to_s)
    redirect_to admin_screens_path, notice: "Pantalla vinculada a #{property.name}."
  rescue ActiveRecord::RecordNotFound, ActiveRecord::RecordInvalid
    redirect_to admin_screens_path, alert: "Revisá el código de 6 dígitos, el nombre y la propiedad. El código dura 10 minutos."
  end

  def show
    no_store
    @preview = true
    render "tvs/show", layout: "tv"
  end

  def update
    if params.key?(:corrected_name)
      if @screen.correct_name(params[:corrected_name], params[:welcome_key])
        redirect_to admin_screens_path, notice: "Saludo actualizado para esta estadía."
      else
        redirect_to admin_screens_path, alert: "Comprobá que la reserva siga vigente e ingresá solo el primer nombre, de hasta 32 caracteres."
      end
    elsif @screen.update(label: params[:label])
      redirect_to admin_screens_path, notice: "Pantalla actualizada."
    else
      redirect_to admin_screens_path, alert: "Ingresá un nombre de hasta 60 caracteres."
    end
  end

  def destroy
    @screen.destroy!
    redirect_to admin_screens_path, notice: "Pantalla desvinculada. Volvé a abrir /tv para obtener otro código."
  end

  private
    def load_screen
      @screen = Screen.paired.find(params[:id])
    end
end
