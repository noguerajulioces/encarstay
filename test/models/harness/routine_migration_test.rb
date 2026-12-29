require "test_helper"
Dir[Rails.root.join("db/migrate/2026122900000{5,6,8}_*.rb")].each { |file| require file }

class Harness::RoutineMigrationTest < ActiveSupport::TestCase
  class Legacy < ActiveRecord::Base
    self.abstract_class = true
  end

  test "upgrading and rolling back keeps the messages, their proposals and the guide" do
    Legacy.establish_connection(adapter: "sqlite3", database: ":memory:")
    Legacy.connection_pool.with_connection do |db|
      db.create_table(:users)
      db.create_table(:guide_entries) { |t| t.string :title_es }
      [ CreateHarness, AddHarnessCredentials ].each { |migration| migrate(db, migration.new, :up) }
      timestamps = { created_at: Time.current, updated_at: Time.current }
      db.insert_fixture({ id: 1 }, "users")
      db.insert_fixture({ title_es: "Museo" }, "guide_entries")
      db.insert_fixture({ **timestamps, user_id: 1, title: "Artículos" }, "harness_conversations")
      db.insert_fixture({ **timestamps, user_id: 1, conversation_id: 1, role: "writing", bot_key: "1", bot_name: "Blog",
        request_id: SecureRandom.uuid, prompt: "Escribí", status: "completed", answer: "Listo" }, "harness_turns")
      db.insert_fixture({ **timestamps, turn_id: 1, kind: "article", data: { title: "Verano" } }, "harness_proposals")

      %i[ up down up ].each do |direction|
        migrate(db, CreateHarnessRoutines.new, direction)
        assert_equal "Listo", db.select_value("SELECT answer FROM harness_turns")
        assert_equal "Verano", db.select_value("SELECT json_extract(data, '$.title') FROM harness_proposals WHERE turn_id = 1")
        assert_equal "Museo", db.select_value("SELECT title_es FROM guide_entries")
      end
      db.insert_fixture({ user_id: 1, turn_id: 1, model_id: "claude", cost_micros: 5, created_at: Time.current }, "harness_usages")
      db.execute("DELETE FROM harness_conversations")
      assert_equal 5, db.select_value("SELECT cost_micros FROM harness_usages WHERE turn_id IS NULL")
    end
  ensure
    Legacy.remove_connection
  end

  private
    def migrate(db, migration, direction)
      migration.suppress_messages { db.transaction { migration.exec_migration(db, direction) } }
    end
end
