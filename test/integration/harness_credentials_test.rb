require "test_helper"
require "support/harness_provider"

class HarnessCredentialsTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include HarnessProvider

  setup do
    @admin = users(:admin)
    @other = User.create!(name: "Luisa", email: "luisa@example.org", password: "secret123", password_confirmation: "secret123")
    @secret = "test-only-#{SecureRandom.hex(18)}"
    @attributes = { provider: "anthropic", name: "Equipo", api_key: @secret }
  end

  test "all credential and model operations require a current administrator" do
    credential = Harness::Credential.create!(@attributes)
    get harness_credentials_path
    assert_redirected_to new_admin_session_path
    get edit_harness_credential_path(credential)
    assert_redirected_to new_admin_session_path
    get edit_harness_bot_configuration_path("research")
    assert_redirected_to new_admin_session_path
    assert_no_changes -> { credential.reload.encrypted_api_key } do
      assert_no_difference [ "Harness::Credential.count", "Harness::Bot.count" ] do
        post harness_credentials_path, params: { credential: @attributes.merge(name: "Otro") }
        assert_redirected_to new_admin_session_path
        patch harness_credential_path(credential), params: { lock_version: 0, credential: { api_key: "replacement" } }
        assert_redirected_to new_admin_session_path
        delete harness_credential_path(credential), params: { lock_version: 0 }
        assert_redirected_to new_admin_session_path
        configure("research", credential)
        assert_redirected_to new_admin_session_path
      end
    end
  end

  test "a key can be added from the chat and assigned to empty compatible bots in my team only" do
    sign_in
    existing = Harness::Credential.create!(@attributes.merge(provider: "openai"))
    configure("seo", existing, "gpt-5.4-mini")
    post harness_credentials_path, params: { credential: @attributes, bot: "research" }
    key = Harness::Credential.last
    assert_redirected_to edit_harness_bot_configuration_path("research", credential_id: key.id)
    follow_redirect!
    assert_select "option[selected][value=?]", key.selection_token
    assert_private(key)
    patch harness_bot_configuration_path("research"), params: {
      bot: selection(key).merge(role: "assistant", user_id: @other.id), apply_to_team: "1"
    }, headers: { "Turbo-Frame" => "model-picker" }, as: :turbo_stream
    assert_turbo_stream action: :replace, target: "chat-route"
    assert_private(key)
    assert_equal [ key, key, existing ], Harness::Bot.team_for(@admin).map(&:credential)
    assert_empty @other.harness_bots
    assert_equal "research", bot("research").role
    post harness_turns_path, params: message_params("research").merge(credential_id: existing.id, model_id: "gpt-5.4-mini")
    turn = Harness::Turn.sole
    assert_equal key, turn.credential
    assert_equal "claude-sonnet-5-6", turn.model_id
    assert_enqueued_with job: Harness::ReplyJob, args: [ turn.id ]
    refute_includes enqueued_jobs.inspect, @secret
  end

  test "another administrator can use the key but cannot see the secret or anyone else's work" do
    sign_in
    post harness_credentials_path, params: { credential: @attributes }
    key = Harness::Credential.sole
    configure("writing", key)
    post harness_turns_path, params: message_params("writing").merge(prompt: "Mi plan privado")
    chat = Harness::Conversation.sole
    chat.turns.sole.update!(status: :completed, answer: "Un lugar privado")
    post harness_bots_path, params: { bot: selection(key).merge(role: "writing", name: "Bot privado", instructions: "Voseo.") }
    personal = @admin.harness_bots.find_by!(built_in: false)
    delete admin_session_path
    sign_in(@other)

    [ harness_credentials_path, edit_harness_credential_path(key), edit_harness_bot_configuration_path("writing") ].each do |path|
      get path
      assert_response :success
      assert_includes response.body, "Equipo"
      assert_private(key)
      assert_select "input[type=password][value]:not([value=''])", count: 0
      refute_includes response.body, "Bot privado"
      refute_includes response.body, "Mi plan privado"
    end
    assert_empty @other.harness_bots
    configure(personal.key, key)
    assert_response :not_found
    configure("writing", key, "claude-haiku-5-5")
    assert_equal "claude-sonnet-5-6", bot("writing").model_id
    assert_equal "claude-haiku-5-5", bot("writing", @other).model_id
    assert_equal key.id, bot("writing", @other).credential_id

    @http.post("https://api.anthropic.com/v1/messages") do |request|
      assert_equal @secret, request.request_headers["x-api-key"]
      body = JSON.parse(request.body)
      assert_equal "claude-haiku-5-5", body["model"]
      refute_includes request.body, @secret
      refute_includes request.body, "Mi plan privado"
      payload = { answer: "Nueva idea", proposals: [] }
      [ 200, { "Content-Type" => "application/json" }, { id: "msg_new", type: "message", role: "assistant",
        model: body["model"], stop_reason: "end_turn", content: [ { type: "text", text: payload.to_json } ] }.to_json ]
    end
    perform_enqueued_jobs only: Harness::ReplyJob do
      post harness_turns_path, params: message_params("writing", @other)
    end
    @http.verify_stubbed_calls
    follow_redirect!
    assert_select ".reply-text", "Nueva idea"
    assert_private(key)
    post search_harness_conversations_path, params: { query: "privado" }
    assert_select "turbo-frame a", count: 0
    post search_harness_conversations_path, params: { query: "Nueva idea" }
    assert_select "turbo-frame a", "Hola"
    post search_harness_conversations_path, params: { query: "%" }
    assert_select "turbo-frame a", count: 0
    get harness_conversation_path(chat)
    assert_response :not_found
  end

  test "invalid forms never redisplay a supplied key and only permitted parameters can be set" do
    sign_in
    [ @attributes.merge(provider: "custom"), @attributes.merge(name: ""), @attributes.merge(name: "Equipo #{@secret}") ].each do |invalid|
      assert_no_difference "Harness::Credential.count" do
        post harness_credentials_path, params: { credential: invalid }
      end
      assert_response :unprocessable_entity
      assert_select "[role=alert]"
      assert_select "input[name='credential[api_key]'][type=password]"
      refute_includes response.body, @secret
      refute_includes request.filtered_parameters.inspect, @secret
    end
    post harness_credentials_path, params: { credential: @attributes.merge(encrypted_api_key: "ignored", revoked_at: Time.current) }
    key = Harness::Credential.sole
    assert key.active?
    refute_equal "ignored", key.encrypted_api_key
    refute_includes request.filtered_parameters.inspect, @secret
    post harness_credentials_path, params: { credential: @attributes }
    assert_response :unprocessable_entity
    assert_private(key)
    assert_no_changes -> { key.reload.encrypted_api_key } do
      patch harness_credential_path(key), params: { lock_version: 0, credential: { api_key: " " } }
      assert_response :unprocessable_entity
      assert_private(key)
    end
  end

  test "a single eligible key is suggested but remains unassigned until the administrator confirms" do
    sign_in
    key = Harness::Credential.create!(@attributes)
    other = Harness::Credential.create!(@attributes.merge(provider: "gemini"))

    assert_no_difference "Harness::Bot.count" do
      get edit_harness_bot_configuration_path("research")
      assert_select "option[selected][value=?]", key.selection_token
      assert_select "option[selected][value=?]", other.selection_token, count: 0
      get edit_harness_bot_configuration_path("writing")
      assert_select "option[selected][value=?]", key.selection_token, count: 0
      patch harness_bot_configuration_path("research"), params: { bot: { model_id: "claude-sonnet-5-6" } }
      assert_response :bad_request
    end

    configure("research", key)
    second = Harness::Credential.create!(@attributes.merge(name: "Segunda", api_key: "test-only-2"))
    configure("writing", second, "claude-haiku-5-5")
    get harness_root_path(bot: "writing")
    assert_select "#chat-route .route-name", "Segunda"
    post harness_turns_path, params: message_params("writing")
    get harness_conversation_path(Harness::Conversation.sole)
    assert_select "h1", "Hola"
    assert_equal [ second.id, "claude-haiku-5-5" ], Harness::Turn.sole.values_at(:credential_id, :model_id)
    assert_equal key, bot("research").credential
    assert_private(second)
  end

  test "rotation rejects stale edits, selections, queued jobs and retries without sending a request" do
    sign_in
    key = Harness::Credential.create!(@attributes)
    configure("research", key)
    stale_message = message_params("research")
    stale_selection = selection(key)
    post harness_turns_path, params: message_params("research")
    turn = Harness::Turn.sole
    patch harness_credential_path(key), params: {
      lock_version: 0, credential: { api_key: "replacement-value", name: "New", provider: "openai" }
    }
    assert_redirected_to harness_credentials_path
    key.reload
    assert_equal [ 1, "Equipo", "anthropic" ], key.values_at(:lock_version, :name, :provider)
    refute_includes request.filtered_parameters.inspect, "replacement-value"
    assert_no_changes -> { key.reload.encrypted_api_key } do
      delete harness_credential_path(key), params: { lock_version: 0 }
      assert_redirected_to harness_credentials_path
      assert_match(/modificó/, flash[:alert])
      patch harness_credential_path(key), params: { lock_version: 0, credential: { api_key: "other" } }
      assert_redirected_to harness_credentials_path
    end
    patch harness_bot_configuration_path("writing"), params: { bot: stale_selection }
    assert_response :unprocessable_entity
    refute bot("writing").configured?
    assert_no_enqueued_jobs do
      post harness_turns_path, params: stale_message
      assert_response :unprocessable_entity
      assert_select "textarea", text: "Hola"
      assert_select "[role=alert]", /cambió/
      Harness::ReplyJob.perform_now(turn.id)
      assert turn.reload.failed?
      assert_equal Harness::Turn::ROUTE_ERROR, turn.error_message
      post retry_harness_turn_path(turn)
      assert_redirected_to harness_conversation_path(turn.conversation)
    end
    delete harness_credential_path(key), params: { lock_version: 1 }
    assert_redirected_to harness_credentials_path
    assert_nil key.reload.encrypted_api_key
    get harness_root_path
    assert_select "button[aria-label=Enviar][disabled]"
    get edit_harness_credential_path(key)
    assert_response :not_found
    get harness_conversation_path(turn.conversation)
    assert_select ".question", text: /Hola/
    assert_select "button", text: "Reintentar", count: 0
  end

  test "built-in profiles have stable symbolic URLs and incompatible models cannot be selected" do
    sign_in
    key = Harness::Credential.create!(@attributes)
    configure("research", key)
    agenda = bot("research")
    get edit_harness_bot_path(agenda.id)
    assert_response :not_found
    patch harness_bot_path(agenda.id), params: { bot: { name: "Otro", role: "assistant" } }
    assert_response :not_found
    delete harness_bot_path(agenda.id)
    assert_response :not_found
    configure(agenda.id, key)
    assert_response :not_found
    gemini = Harness::Credential.create!(@attributes.merge(name: "Google", provider: "gemini"))
    configure("research", gemini, "gemini-3.8-flash")
    assert_response :unprocessable_entity
    assert_equal key, agenda.reload.credential
    configure("writing", key, "gpt-5.4-mini")
    assert_response :unprocessable_entity
    configure("writing", gemini, "gemini-3.8-flash")
    assert_equal gemini, bot("writing").credential
    patch harness_bot_configuration_path("writing"), params: { bot: { credential_token: "", model_id: "" } }
    refute bot("writing").configured?
  end

  private
    def sign_in(user = @admin)
      post admin_session_path, params: { email: user.email, password: "secret123" }
      assert_response :redirect
    end

    def bot(key, user = @admin)
      Harness::Bot.team_for(user).find { |member| member.key == key }
    end

    def configure(bot_key, key, model = "claude-sonnet-5-6")
      patch harness_bot_configuration_path(bot_key), params: { bot: selection(key, model) }
    end

    def selection(key, model = "claude-sonnet-5-6")
      { credential_token: key.selection_token, model_id: model }
    end

    def message_params(bot_key, user = @admin)
      { bot: bot_key, expected_route: bot(bot_key, user).route_token, prompt: "Hola", request_id: SecureRandom.uuid }
    end

    def assert_private(key)
      assert_includes response.headers.fetch("Cache-Control"), "no-store"
      refute_includes response.body, @secret
      refute_includes response.body, key.encrypted_api_key
    end
end
