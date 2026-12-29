class CreateAirbnbStatements < ActiveRecord::Migration[8.1]
  def change
    create_table :airbnb_statements do |t|
      t.date :starts_on, null: false
      t.date :ends_on, null: false
      t.date :issued_on, null: false
      t.json :summary, null: false
      t.json :listings, null: false
      t.json :months, null: false
      t.json :types, null: false
      t.json :methods_breakdown, null: false
      t.timestamps
      t.index [ :starts_on, :ends_on, :issued_on ], unique: true
    end
  end
end
