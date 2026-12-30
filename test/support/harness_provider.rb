module HarnessProvider
  extend ActiveSupport::Concern

  included do
    setup do
      @old_adapter = RubyLLM.config.faraday_adapter
      stubs = @http = Faraday::Adapter::Test::Stubs.new
      RubyLLM.config.faraday_adapter = Class.new(Faraday::Adapter::Test) do
        define_method(:initialize) { |app| super(app, stubs) }
      end
    end

    teardown do
      RubyLLM.config.faraday_adapter = @old_adapter
    end
  end

  private
    def respond_with(payload, search: nil, exhausted: false, stop_reason: "end_turn")
      content = []
      if search
        content << { type: "text", text: "Busco fuentes." }
        content << { type: "server_tool_use", id: "srvtoolu_123", name: "web_search", input: { query: "Encarnación" } }
        content << { type: "web_search_tool_result", tool_use_id: "srvtoolu_123", content: search }
      end
      if exhausted
        error = { type: "web_search_tool_result_error", error_code: "max_uses_exceeded" }
        content << { type: "server_tool_use", id: "srvtoolu_124", name: "web_search", input: { query: "Itapúa" } }
        content << { type: "web_search_tool_result", tool_use_id: "srvtoolu_124", content: error }
      end
      content << { type: "text", text: payload.is_a?(String) ? payload : payload.to_json }
      @http.post("/v1/messages") do |env|
        @provider_request = JSON.parse(env.body)
        result = { id: "msg_01", type: "message", role: "assistant", model: @provider_request.fetch("model"), stop_reason:, content:,
          usage: { input_tokens: 10, output_tokens: 5 } }
        [ 200, { "Content-Type" => "application/json" }, result.to_json ]
      end
    end
end
