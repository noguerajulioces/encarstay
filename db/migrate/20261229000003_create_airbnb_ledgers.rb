class CreateAirbnbLedgers < ActiveRecord::Migration[8.1]
  def change
    create_table :airbnb_ledgers do |t|
      t.date :starts_on, null: false
      t.date :ends_on, null: false
      t.json :payments, null: false
      t.timestamps
      t.index [ :starts_on, :ends_on ], unique: true
    end
  end
end
