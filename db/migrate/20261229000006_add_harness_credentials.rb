class AddHarnessCredentials < ActiveRecord::Migration[8.1]
  def change
    create_table :harness_credentials do |t|
      t.string :provider, null: false
      t.string :name, null: false
      t.text :encrypted_api_key
      t.datetime :revoked_at
      t.integer :lock_version, null: false, default: 0
      t.timestamps

      t.index [ :provider, :name ], unique: true
      t.check_constraint "(revoked_at IS NULL) = (encrypted_api_key IS NOT NULL)", name: "active_credential_has_key"
    end

    add_column :harness_bots, :built_in, :boolean, null: false, default: false
    add_index :harness_bots, [ :user_id, :role ], unique: true, where: "built_in = 1", name: "one_builtin_per_role"
    add_reference :harness_bots, :credential, foreign_key: { to_table: :harness_credentials }
    add_column :harness_bots, :model_id, :string
    add_check_constraint :harness_bots, "(credential_id IS NULL) = (model_id IS NULL)", name: "bot_route"

    # SQLite rebuilds harness_turns here. A cascading foreign key would erase existing proposals.
    remove_foreign_key :harness_proposals, :harness_turns, column: :turn_id, on_delete: :cascade
    add_reference :harness_turns, :credential, foreign_key: { to_table: :harness_credentials }
    add_column :harness_turns, :model_id, :string
    add_column :harness_turns, :credential_version, :integer
    add_check_constraint :harness_turns,
      "(credential_id IS NULL) = (model_id IS NULL) AND (credential_id IS NULL) = (credential_version IS NULL)",
      name: "turn_route"
    add_foreign_key :harness_proposals, :harness_turns, column: :turn_id, on_delete: :cascade
  end
end
