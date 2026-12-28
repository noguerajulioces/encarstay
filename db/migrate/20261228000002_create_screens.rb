class CreateScreens < ActiveRecord::Migration[8.1]
  def change
    create_table :screens do |t|
      t.references :property, foreign_key: true
      t.string :token_digest, null: false, index: { unique: true }
      t.string :pairing_code, index: { unique: true }
      t.string :label, limit: 60
      t.datetime :last_seen_at
      t.datetime :reload_requested_at
      t.timestamps
    end
  end
end
