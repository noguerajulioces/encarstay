class CreateHarness < ActiveRecord::Migration[8.1]
  def change
    create_table :harness_bots do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.string :role, null: false
      t.text :instructions, null: false
      t.timestamps
    end

    create_table :harness_conversations do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :title, null: false
      t.timestamps
    end

    create_table :harness_turns do |t|
      t.references :conversation, null: false, foreign_key: { to_table: :harness_conversations, on_delete: :cascade }
      t.references :user, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.string :request_id, null: false
      t.string :bot_key, null: false
      t.string :bot_name, null: false
      t.string :role, null: false
      t.text :instructions
      t.text :prompt, null: false
      t.json :reference, null: false, default: {}
      t.string :status, null: false, default: "queued"
      t.integer :lock_version, null: false, default: 0
      t.text :answer
      t.string :error_message
      t.timestamps

      t.index [ :user_id, :request_id ], unique: true
      t.index :conversation_id, unique: true, where: "status IN ('queued', 'running')", name: "one_active_turn_per_conversation"
    end

    create_table :harness_proposals do |t|
      t.references :turn, null: false, foreign_key: { to_table: :harness_turns, on_delete: :cascade }
      t.string :kind, null: false
      t.json :data, null: false
      t.integer :record_id
      t.timestamps
    end
  end
end
