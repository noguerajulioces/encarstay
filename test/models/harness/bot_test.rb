require "test_helper"

class Harness::BotTest < ActiveSupport::TestCase
  setup do
    @user = users(:admin)
    @credential = Harness::Credential.create!(provider: "anthropic", name: "Editorial", api_key: "test-only")
    @research = Harness::Bot.team_for(@user).first
  end

  test "a saved built-in preserves its key and stays distinct from custom bots with the same role" do
    refute @research.persisted?
    assert @research.built_in?
    refute @research.configured?
    assert_nil @research.route_token
    custom = @user.harness_bots.create!(name: "Eventos", role: "research", instructions: "Buscá ferias.")
    @research.update!(credential: @credential, model_id: "claude-sonnet-5-6")
    team = Harness::Bot.team_for(@user)
    assert_equal [ "research", "writing", "seo", custom.id.to_s ], team.map(&:key)
    assert_equal @research, team.first
    assert team.first.configured?
    refute team.last.configured?
    refute @research.update(name: "Eventos")
    refute @research.reload.update(role: "seo", name: "SEO y GEO")
    refute @research.reload.update(built_in: false, instructions: "Otro")
    refute custom.update(built_in: true, name: "Agenda local")
    @research.reload.destroy!
    assert_no_difference "Harness::Bot.count" do
      reset = Harness::Bot.team_for(@user).first
      assert_equal "research", reset.key
      refute reset.configured?
    end
  end

  test "a route needs an active credential and a model compatible with the role" do
    gemini = Harness::Credential.create!(provider: "gemini", name: "Texto", api_key: "other-key")
    refute @research.update(credential: gemini, model_id: "gemini-3.8-flash")
    refute @research.update(credential: nil)
    refute @research.update(credential: @credential, model_id: " ")
    refute @research.update(model_id: "https://example.com")
    @research.update!(model_id: "  claude-sonnet-5-6 ")
    assert_equal "claude-sonnet-5-6", @research.model_id
    token = @research.route_token
    @credential.update!(api_key: "replacement")
    assert @research.reload.configured?
    refute_equal token, @research.route_token
    @credential.revoke!
    refute @research.reload.configured?
    refute @research.valid?
    @research.update!(credential: nil, model_id: "")
    assert_nil @research.reload.model_id
    assert_nil @research.credential_id
  end
end
