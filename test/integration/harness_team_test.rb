require "test_helper"

class HarnessTeamTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:admin)
    post admin_session_path, params: { email: @admin.email, password: "secret123" }
    assert_response :redirect
  end

  test "profile cards keep the chosen role and custom model on creation, validation and edit" do
    get new_harness_bot_path
    assert_select "fieldset" do
      assert_select "legend", "Perfil y permisos"
      assert_select "label input[type=radio][name='bot[role]'][required]", count: 4
      assert_select "input[type=radio][value=assistant][checked]"
      assert_select "label", /Eventos y fuentes.*web/m
      assert_select "label", /Artículos del blog.*borrador/m
      assert_select "label", /Visibilidad en buscadores.*sitio/m
      assert_select "label", /Asistente de texto.*chat/m
    end

    key = Harness::Credential.create!(provider: "openrouter", name: "Textos", api_key: "test-team-private")
    fields = { role: "writing", instructions: "Usá frases breves.", credential_token: key.selection_token, model_id: "qwen/otro" }
    post harness_bots_path, params: { bot: fields }
    assert_response :unprocessable_entity
    assert_select "[role=alert]"
    assert_select "input[type=radio][value=writing][checked]"
    assert_select "option[selected][value=?]", key.selection_token
    assert_select "input[name='bot[model_id]'][value='qwen/otro']"

    post harness_bots_path, params: { bot: fields.merge(name: "Cronista") }
    bot = @admin.harness_bots.sole
    assert_redirected_to harness_root_path(bot: bot.key)
    get edit_harness_bot_path(bot)
    assert_select "input[type=radio][value=writing][checked]"
    assert_select "input[name='bot[model_id]'][value='qwen/otro']"
    patch harness_bot_path(bot), params: { bot: fields.merge(role: "seo") }
    assert_redirected_to harness_root_path(bot: bot.key)
    assert_equal [ "seo", "qwen/otro" ], bot.reload.values_at(:role, :model_id)
  end

  test "setup tracks compatible models for my team only, including when a shared key is revoked" do
    other = User.create!(name: "Ana", email: "ana@example.org", password: "secret123", password_confirmation: "secret123")
    other.harness_bots.create!(name: "Equipo ajeno", role: "assistant", instructions: "Ayudá.")
    get harness_credentials_path
    assert_select "[role=progressbar][aria-valuenow='0'][aria-valuemax='3']"
    assert_select "main a[href=?]", new_harness_credential_path, "Agregar clave"
    assert_select "ol li", text: /Sin configurar/, count: 3
    refute_includes response.body, "Equipo ajeno"

    key = Harness::Credential.create!(provider: "openai", name: "Prensa", api_key: "test-team-private")
    bot = @admin.harness_bots.create!(name: "Editor", role: "writing", instructions: "Revisá.", credential: key, model_id: "gpt-editor")
    get harness_credentials_path
    assert_select "[role=progressbar][aria-valuenow='1'][aria-valuemax='4']"
    assert_select "ol li", /Editor.*Prensa.*gpt-editor/m
    assert_select "ol a[href=?]", edit_harness_bot_configuration_path(bot.key), "Cambiar"
    assert_select "ol a[href=?]", edit_harness_bot_configuration_path("research"), "Configurar"
    assert_select "main a[href=?]", edit_harness_credential_path(key), "Reemplazar"
    refute_includes response.body, "test-team-private"

    patch harness_bot_configuration_path("research"), params: {
      bot: { credential_token: key.selection_token, model_id: "gpt-5.4-mini" }, apply_to_team: "1"
    }
    get harness_credentials_path
    assert_select "[role=progressbar][aria-valuenow='4'][aria-valuemax='4']"
    assert_select "ol li a", text: "Cambiar", count: 4
    assert_select "ol li", /Editor.*gpt-editor/m

    delete harness_credential_path(key), params: { lock_version: key.lock_version }
    follow_redirect!
    assert_select "[role=progressbar][aria-valuenow='0'][aria-valuemax='4']"
    assert_select "ol li", text: /Sin configurar/, count: 4
    refute_includes response.body, "gpt-editor"
  end

  test "standalone setup follows redirects, but setup inside a chat stays in the dialog" do
    [ edit_harness_bot_configuration_path("research"), new_harness_credential_path ].each do |path|
      get path
      assert_select 'turbo-frame#model-picker[target="_top"]'
      get path, headers: { "Turbo-Frame" => "model-picker" }
      assert_select "turbo-frame#model-picker:not([target])"
    end
  end

  test "the provider comparison explains search restrictions before the first key and inside the model dialog" do
    get harness_credentials_path
    assert_provider_comparison
    get edit_harness_bot_configuration_path("research"), headers: { "Turbo-Frame" => "model-picker" }
    assert_select "turbo-frame#model-picker" do
      assert_select "a[href=?]", new_harness_credential_path(bot: "research"), "Agregar clave"
      assert_provider_comparison
    end

    key = Harness::Credential.create!(provider: "anthropic", name: "Eventos", api_key: "test-team-private")
    Harness::Credential.create!(provider: "gemini", name: "Textos", api_key: "test-team-second")
    get edit_harness_bot_configuration_path("research"), headers: { "Turbo-Frame" => "model-picker" }
    assert_select "turbo-frame#model-picker" do
      assert_select "form[data-model-picker-role-value=research]" do
        assert_select "input[type=radio]", count: 0
        assert_select "option[data-search=true][selected][value=?]", key.selection_token
        assert_select "option[data-search=false][disabled]", /Google Gemini/
        assert_select "input[type=submit][value='Guardar modelo']"
      end
      assert_provider_comparison
    end
    refute_includes response.body, "test-team-private"
    refute_includes response.body, "test-team-second"
    get new_harness_bot_path
    assert_select "option[data-search=false]:not([disabled])", /Google Gemini/
  end

  private
    def assert_provider_comparison
      assert_select "details:not([open])", text: /Comparar proveedores/ do
        assert_select "p", /Agenda local.*búsqueda web/
        assert_select "table thead th[scope=col]", count: 3
        assert_select "table tbody tr", count: 4
        assert_select "tr", /Anthropic.*claude-sonnet-5-6.*Sí/m
        assert_select "tr", /OpenAI.*gpt-5.4-mini.*Sí/m
        assert_select "tr", /Google Gemini.*gemini-3.8-flash.*No/m
        assert_select "tr", %r{OpenRouter.*qwen/qwen3.6-plus.*No}m
      end
    end
end
