require "test_helper"
require "support/harness_provider"

class HarnessProviderTest < ActiveSupport::TestCase
  include HarnessProvider

  test "only the configured vendors can receive keys and all suggested models work for the advertised roles" do
    assert_raises(KeyError) { Harness::Provider.fetch("https://outside.example") }
    assert_raises(KeyError) { Harness::Provider.fetch("custom") }
    Harness::Provider.all.each do |provider|
      assert_equal provider, Harness::Provider.fetch(provider.id)
      provider.models.each do |model_id|
        assert provider.supports?(role: "writing", model_id:)
        assert provider.supports?(role: "seo", model_id:)
        assert provider.supports?(role: "assistant", model_id:)
        assert_equal provider.web_search?, provider.supports?(role: "research", model_id:)
      end
    end
  end

  test "OpenRouter model identifiers require a single safe vendor and model, and no tools" do
    provider = Harness::Provider.fetch("openrouter")
    assert provider.supports?(role: "writing", model_id: "qwen/qwen3.6-plus")
    assert provider.supports?(role: "seo", model_id: "other-lab/new_model-4.3")
    [ "gpt-5.4", "https://example.org/chat", "../other", "lab/model:online", "lab/../other",
      "lab/model?token", "lab/model#tag", "lab/model/tool", "lab/gpt-image-1", "lab/a%20b" ].each do |model_id|
      refute provider.supports?(role: "assistant", model_id:)
    end
    refute provider.supports?(role: "research", model_id: provider.models.first)
  end

  test "explicit text models stay with their vendor and unverified models cannot research" do
    anthropic = Harness::Provider.fetch("anthropic")
    openai = Harness::Provider.fetch("openai")
    gemini = Harness::Provider.fetch("gemini")
    assert anthropic.supports?(role: "assistant", model_id: "claude-sonnet-5-5")
    assert openai.supports?(role: "writing", model_id: "gpt-5.4-mini-2026-03-17")
    assert openai.supports?(role: "assistant", model_id: "gpt-5.4-pro")
    assert openai.supports?(role: "assistant", model_id: "o3")
    assert openai.supports?(role: "seo", model_id: "o4-mini")
    assert gemini.supports?(role: "seo", model_id: "gemini-3.1-flash-lite-preview")
    assert anthropic.supports?(role: "research", model_id: "claude-sonnet-5-6")
    assert openai.supports?(role: "research", model_id: "gpt-5.4-mini")
    refute openai.supports?(role: "research", model_id: "gpt-9.8-mini")
    refute gemini.supports?(role: "research", model_id: "gemini-3.8-flash")
    refute anthropic.supports?(role: "assistant", model_id: "gpt-5.4-mini")
    refute openai.supports?(role: "writing", model_id: "gpt-image-2")
    refute gemini.supports?(role: "seo", model_id: "gemini-2.5-flash-image")
    refute openai.supports?(role: "publisher", model_id: "gpt-5.4-mini")
  end

  test "unsafe model paths and credentials cannot reach the transport" do
    provider = Harness::Provider.fetch("gemini")
    [ nil, "", "https://outside.example", "gemini-3.5/../../admin", "gemini-3.5?key=x", "gemini-3.5#suffix",
      "gemini-3.5:method", "gemini-3.5%2F", "gemini-3.5\n", "gemini-#{'1' * 200}", "gemini--flash",
      "gemini-3..5", "gemini-3.5.", "gemini-3.5\\path" ].each do |model_id|
      refute provider.supports?(role: "assistant", model_id:)
      assert_raises(Harness::Assistant::Error) { provider.chat(role: "assistant", model_id:, api_key: "test-only") }
    end
    [ nil, "", "  ", "value\r\nX-Test: value" ].each do |api_key|
      assert_raises(Harness::Assistant::Error) { provider.chat(role: "writing", model_id: "gemini-3.8-flash", api_key:) }
    end
    assert_raises(Harness::Assistant::Error) do
      provider.chat(role: "research", model_id: "gemini-3.8-flash", api_key: "test-only")
    end
  end

  test "independent OpenAI chats use only their credential, official endpoint and explicit model" do
    config = RubyLLM.config
    overrides = { openai_api_key: "global-key", openai_api_base: "https://outside.example/v1",
      openai_organization_id: "global-org", openai_project_id: "global-project", request_headers: { "X-Extra" => "global" } }
    previous = overrides.keys.index_with { |key| config.public_send(key) }
    overrides.each { |key, value| config.public_send("#{key}=", value) }
    provider = Harness::Provider.fetch("openai")
    first = provider.chat(api_key: "first-key", role: "writing", model_id: "gpt-9.8-custom_1")
    second = provider.chat(api_key: "second-key", role: "assistant", model_id: "gpt-5.4")

    requests = []
    @http.post("https://api.openai.com/v1/responses") do |env|
      refute env.request_headers.key?("OpenAI-Organization")
      refute env.request_headers.key?("OpenAI-Project")
      refute env.request_headers.key?("X-Extra")
      body = JSON.parse(env.body)
      assert_nil body["tools"]
      assert_equal false, body["store"]
      refute_match(/first-key|second-key|global-key/, env.body)
      requests << [ env.request_headers["Authorization"], body["model"], body["input"].sole["content"] ]
      output = [ { type: "message", role: "assistant", content: [ { type: "output_text", text: "Listo" } ] } ]
      [ 200, { "Content-Type" => "application/json" }, { status: "completed", output: }.to_json ]
    end

    assert_equal "Listo", second.ask("Segundo").content
    assert_equal "Listo", first.ask("Primero").content
    assert_equal [ [ "Bearer second-key", "gpt-5.4", "Segundo" ],
      [ "Bearer first-key", "gpt-9.8-custom_1", "Primero" ] ], requests
    assert_equal "global-key", config.openai_api_key
    assert_equal "https://outside.example/v1", config.openai_api_base
  ensure
    previous.each { |key, value| config.public_send("#{key}=", value) }
  end

  test "Anthropic authentication stays in its own header" do
    @http.post("https://api.anthropic.com/v1/messages") do |env|
      assert_equal "anthropic-private-key", env.request_headers["x-api-key"]
      refute env.request_headers.key?("Authorization")
      refute_includes env.body, "anthropic-private-key"
      assert_equal "claude-sonnet-5-5", JSON.parse(env.body).fetch("model")
      result = { role: "assistant", content: [ { type: "text", text: "Listo" } ], stop_reason: "end_turn" }
      [ 200, { "Content-Type" => "application/json" }, result.to_json ]
    end
    chat = Harness::Provider.fetch("anthropic").chat(api_key: "anthropic-private-key", role: "writing", model_id: "claude-sonnet-5-5")
    assert_equal "Listo", chat.ask("Hola").content
  end
end
