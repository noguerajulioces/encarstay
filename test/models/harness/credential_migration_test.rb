require "test_helper"
require_relative "../../../db/migrate/20261229000005_create_harness"
require_relative "../../../db/migrate/20261229000006_add_harness_credentials"

class Harness::CredentialMigrationTest < ActiveSupport::TestCase
  class Legacy < ActiveRecord::Base
    self.abstract_class = true
  end

  test "upgrading and rolling back keeps custom bots, messages and attached proposals" do
    Legacy.establish_connection(adapter: "sqlite3", database: ":memory:")
    Legacy.connection_pool.with_connection do |db|
      db.create_table(:users)
      migrate(db, CreateHarness.new, :up)
      timestamps = { created_at: Time.current, updated_at: Time.current }
      db.insert_fixture({ id: 1 }, "users")
      db.insert_fixture({ **timestamps, user_id: 1, role: "writing", name: "Blog", instructions: "Voseo" }, "harness_bots")
      db.insert_fixture({ **timestamps, user_id: 1, title: "Artículos" }, "harness_conversations")
      db.insert_fixture({ **timestamps, user_id: 1, conversation_id: 1, role: "writing", bot_key: "1", bot_name: "Blog",
        request_id: SecureRandom.uuid, prompt: "Escribí", status: "completed", answer: "Listo" }, "harness_turns")
      db.insert_fixture({ **timestamps, turn_id: 1, kind: "article", data: { title: "Verano" } }, "harness_proposals")

      %i[ up down ].each do |direction|
        migrate(db, AddHarnessCredentials.new, direction)
        assert_equal "Blog", db.select_value("SELECT name FROM harness_bots")
        assert_equal "Listo", db.select_value("SELECT answer FROM harness_turns")
        assert_equal "Verano", db.select_value("SELECT json_extract(data, '$.title') FROM harness_proposals WHERE turn_id = 1")
      end
      db.execute("DELETE FROM harness_turns")
      assert_equal 0, db.select_value("SELECT COUNT(*) FROM harness_proposals")
    end
  ensure
    Legacy.remove_connection
  end

  private
    def migrate(db, migration, direction)
      migration.suppress_messages { db.transaction { migration.exec_migration(db, direction) } }
    end
end
