class AddReadSyncNotificationsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :read_sync_notifications, :json, null: false, default: []
  end
end
