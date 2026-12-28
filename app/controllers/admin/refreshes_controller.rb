class Admin::RefreshesController < Admin::BaseController
  def create
    Screen.paired.find(params[:screen_id]).update!(reload_requested_at: Time.current)
    redirect_to admin_screens_path, notice: "La pantalla volverá a cargar en su próxima consulta."
  end
end
