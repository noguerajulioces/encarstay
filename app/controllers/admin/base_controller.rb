class Admin::BaseController < ApplicationController
  layout "admin"
  before_action :require_admin

  private
    def require_admin
      no_store
      Current.user = User.find_by(id: session[:user_id])
      return if Current.user

      session[:return_to_harness] = controller_path.start_with?("harness/")
      redirect_to new_admin_session_path, alert: "Iniciá sesión para continuar."
    end
end
