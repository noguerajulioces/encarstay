class AddWelcomeSettings < ActiveRecord::Migration[8.1]
  def change
    change_table :properties do |t|
      t.string :arrival_time, default: "14:00", null: false
      t.string :departure_time, default: "10:00", null: false
      t.integer :welcome_lead_minutes, null: false, default: 90
      t.string :welcome_locale, default: "es", null: false
      t.string :welcome_text
      t.integer :welcome_photo_id
      t.string :wifi_name
    end

    change_table :screens do |t|
      t.string :welcome_key
      t.string :corrected_name
      t.datetime :correction_until
    end
  end
end
