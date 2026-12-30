class CreateHarnessMetricSources < ActiveRecord::Migration[8.1]
  def up
    create_table :harness_metric_sources do |t|
      t.string :name, null: false, index: { unique: true }
      t.string :property, null: false
      t.text :encrypted_secret, null: false
      t.datetime :failed_at
      t.timestamps
    end

    add_column :harness_turns, :metrics, :json
  end

  # remove_column rebuilds the table in SQLite and its cascades would erase proposals.
  def down
    execute "ALTER TABLE harness_turns DROP COLUMN metrics"
    drop_table :harness_metric_sources
  end
end
