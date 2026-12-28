class CreateAirbnbReservations < ActiveRecord::Migration[8.1]
  def change
    create_table :gmail_connections do |t|
      t.string :mailbox, null: false, default: "airbnb", index: { unique: true }
      t.text :encrypted_refresh_token, null: false
      t.datetime :synced_at
      t.datetime :started_at
      t.text :page_token
      t.datetime :failed_at
      t.integer :unrecognized, default: 0, null: false
      t.timestamps
    end

    create_table :airbnb_reservations do |t|
      t.string :code, null: false, index: { unique: true }
      t.string :listing_id
      t.string :first_name
      t.date :starts_on
      t.date :ends_on
      t.string :arrival_time
      t.string :departure_time
      t.datetime :confirmed_at
      t.datetime :changed_at
      t.datetime :cancelled_at
      t.timestamps
      t.index [ :listing_id, :starts_on, :ends_on ]
    end
  end
end
