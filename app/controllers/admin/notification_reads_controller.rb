class Admin::NotificationReadsController < Admin::BaseController
  def create
    mark(read: true)
  end

  def destroy
    mark(read: false)
  end

  private
    def mark(read:)
      SyncNotifications.mark(Current.user, params.expect(notifications: []), read:)
      redirect_to admin_root_path(avisos: params[:avisos] == "unread" ? "unread" : "all"), status: :see_other
    end
end
