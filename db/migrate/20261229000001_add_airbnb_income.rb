class AddAirbnbIncome < ActiveRecord::Migration[8.1]
  def change
    add_column :properties, :income_owner, :string
    add_column :properties, :cleaning_recipient, :string, default: "Julio", null: false

    change_table :gmail_connections do |t|
      t.datetime :income_started_at
      t.datetime :income_synced_at
      t.datetime :income_failed_at
      t.text :income_page_token
    end

    create_table :airbnb_income_events do |t|
      t.references :gmail_connection, null: false, foreign_key: { on_delete: :cascade }
      t.string :message_id, null: false, index: { unique: true }
      t.string :kind, null: false
      t.datetime :received_at, null: false
      t.json :details, null: false
      t.timestamps
    end
  end
end
