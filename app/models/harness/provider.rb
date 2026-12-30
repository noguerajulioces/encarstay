# frozen_string_literal: true

class Harness::Provider < Data.define(:id, :name, :models, :prefix, :search_options)
  # Without the country, because Anthropic rejects PY.
  LOCATION = { type: "approximate", city: "Encarnación", region: "Itapúa", timezone: "America/Asuncion" }.freeze
  SEARCH_ROLES = %w[ research writing ].freeze
  MODEL_ID = /\A[a-zA-Z0-9]+(?:[._-][a-zA-Z0-9]+)*\z/
  NON_CHAT = /(?:\A|[._-])(?:audio|embeddings?|image|live|realtime|search|transcribe|tts|video)(?:[._-]|\z)/i
  PROVIDERS = [
    new(id: "anthropic", name: "Anthropic", prefix: /\Aclaude-/,
      models: %w[ claude-sonnet-5-6 claude-haiku-5-5 claude-opus-5-6 claude-sonnet-4-6 ].freeze,
      search_options: { user_location: LOCATION, max_uses: 4 }.freeze),
    new(id: "openai", name: "OpenAI", prefix: /\A(?:gpt-|o[34](?:-|\z))/,
      models: %w[ gpt-5.4-mini gpt-5.4 gpt-5.5 gpt-5.6 ].freeze,
      search_options: { user_location: LOCATION }.freeze),
    new(id: "gemini", name: "Google Gemini", prefix: /\Agemini-/,
      models: %w[ gemini-3.8-flash gemini-3.1-flash-lite gemini-pro-latest ].freeze,
      search_options: nil),
    new(id: "openrouter", name: "OpenRouter", prefix: nil,
      models: %w[ openai/gpt-5.4-mini anthropic/claude-sonnet-5.6 google/gemini-3.8-flash qwen/qwen3.6-plus ].freeze,
      search_options: nil)
  ].index_by(&:id).freeze

  def self.all
    PROVIDERS.values
  end

  def self.fetch(id)
    PROVIDERS.fetch(id)
  end

  def web_search?
    search_options.present?
  end

  # Only the suggested models are known to combine search with a structured answer.
  def searches?(role:, model_id:)
    web_search? && SEARCH_ROLES.include?(role) && models.include?(model_id)
  end

  def supports?(role:, model_id:)
    return false unless Harness::Bot::ROLES.include?(role)
    return false unless model_id.is_a?(String) && model_id.ascii_only? && model_id.bytesize <= 100
    return searches?(role:, model_id:) if role == "research"

    if id == "openrouter"
      vendor, model_id = model_id.split("/", 2)
      return false unless MODEL_ID.match?(vendor) && model_id
    else
      return false unless prefix.match?(model_id)
    end
    MODEL_ID.match?(model_id) && !NON_CHAT.match?(model_id)
  end

  # OpenRouter reports the exact cost of each answer.
  def priced?(model_id)
    id == "openrouter" || RubyLLM.models.find(model_id, provider: id.to_sym).pricing.text_tokens.input.present?
  rescue RubyLLM::ModelNotFoundError
    false
  end

  def chat(api_key:, role:, model_id:)
    unless supports?(role:, model_id:) && api_key.is_a?(String) && api_key.ascii_only? && api_key.match?(/\A[!-~]+\z/)
      raise Harness::Assistant::Error, "Revisá la clave y el modelo de la conexión."
    end

    chat = client(api_key).chat(model: model_id, provider: id.to_sym, protocol: (:responses if id == "openai"), assume_model_exists: true)
    chat.with_provider_options(provider: { require_parameters: true }) if id == "openrouter"
    if searches?(role:, model_id:)
      chat.with_provider_tools(web_search: search_options)
      chat.with_provider_options(max_tool_calls: 4) if id == "openai"
    end
    chat.after_message do |message|
      fields = [ message.content ] + message.web_sources.flat_map { |source| [ source.url, source.title ] }
      if fields.any? { |field| field.to_s.include?(api_key) }
        raise Harness::Assistant::Error, "Descarté una respuesta con datos privados de la conexión."
      end
    end
  end

  private
    def client(api_key)
      config = RubyLLM::Configuration.new
      config.faraday_adapter = RubyLLM.config.faraday_adapter
      config.connect_timeout = 10
      config.request_timeout = 120
      config.max_retries = 0
      config.log_bodies = false
      config.redact_error_messages = true
      case id
      when "anthropic"
        config.anthropic_api_base = "https://api.anthropic.com"
        config.anthropic_api_key = api_key
      when "openai"
        config.openai_api_base = "https://api.openai.com/v1"
        config.openai_api_key = api_key
      when "gemini"
        config.gemini_api_base = "https://generativelanguage.googleapis.com/v1beta"
        config.gemini_api_key = api_key
      when "openrouter"
        config.openrouter_api_base = "https://openrouter.ai/api/v1"
        config.openrouter_api_key = api_key
        config.openrouter_app_name = "Encar Stays"
        config.openrouter_app_url = "https://encarstays.com"
      end
      RubyLLM::Context.new(config)
    end
end
