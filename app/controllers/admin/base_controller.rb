class Admin::BaseController < ApplicationController
  layout "admin"
  before_action :require_admin

  private
    def require_admin
      no_store
      Current.user = User.find_by(id: session[:user_id])
      return if Current.user

      session[:admin_landing] = case controller_path
      when %r{\Aharness/} then harness_root_path
      when "admin/uiarc" then admin_uiarc_path
      else admin_root_path
      end
      redirect_to new_admin_session_path, alert: "Iniciá sesión para continuar."
    end
end
