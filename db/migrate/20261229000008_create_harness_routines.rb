class CreateHarnessRoutines < ActiveRecord::Migration[8.1]
  def up
    create_table :harness_routines do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :bot, null: false, foreign_key: { to_table: :harness_bots, on_delete: :cascade }
      t.string :name, null: false
      t.text :prompt, null: false
      t.json :days, null: false, default: []
      t.integer :hour, null: false
      t.datetime :next_run_at, null: false, index: true
      t.datetime :paused_at
      t.timestamps
    end

    create_table :harness_usages do |t|
      t.references :user, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :turn, foreign_key: { to_table: :harness_turns, on_delete: :nullify }
      t.string :model_id, null: false
      t.integer :input_tokens
      t.integer :output_tokens
      t.integer :searches, null: false, default: 0
      t.integer :cost_micros
      t.datetime :created_at, null: false
      t.index [ :user_id, :created_at ]
    end

    create_table :harness_budgets do |t|
      t.references :user, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.integer :limit_cents, null: false, default: 1000
      t.timestamps
    end

    # No foreign key: the drafts of a deleted task stay in the inbox.
    add_column :harness_turns, :routine_id, :integer
    add_index :harness_turns, :routine_id
    add_column :harness_turns, :attempts, :integer, null: false, default: 1
    add_column :harness_proposals, :dismissed_at, :datetime
    add_column :guide_entries, :source_url, :string
  end

  # remove_column rebuilds the table in SQLite and its cascades would erase messages and proposals.
  def down
    execute "ALTER TABLE guide_entries DROP COLUMN source_url"
    execute "ALTER TABLE harness_proposals DROP COLUMN dismissed_at"
    remove_index :harness_turns, :routine_id
    execute "ALTER TABLE harness_turns DROP COLUMN attempts"
    execute "ALTER TABLE harness_turns DROP COLUMN routine_id"
    drop_table :harness_budgets
    drop_table :harness_usages
    drop_table :harness_routines
  end
end
