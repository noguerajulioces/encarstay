class CreateAirbnbGuestNames < ActiveRecord::Migration[8.1]
  def up
    create_table :airbnb_guest_names do |t|
      t.string :code, null: false, index: { unique: true }
      t.string :name, null: false
      t.string :source, null: false
      t.datetime :confirmed_at
      t.timestamps
    end

    execute <<~SQL
      INSERT INTO airbnb_guest_names (code, name, source, confirmed_at, created_at, updated_at)
      SELECT code, first_name, 'gmail', confirmed_at, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM airbnb_reservations
      WHERE first_name IS NOT NULL AND TRIM(first_name) <> '' AND cancelled_at IS NULL
    SQL
  end

  def down
    drop_table :airbnb_guest_names
  end
end
