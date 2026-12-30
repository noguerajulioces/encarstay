class Harness::Usage < ApplicationRecord
  # Anthropic and OpenAI charge US$ 10 per 1,000 searches, apart from tokens.
  SEARCH_MICROS = 10_000
  SEARCHES = %w[ web_search_tool_result web_search_call ].freeze

  belongs_to :user
  belongs_to :turn, optional: true

  def self.record!(turn, message)
    searches = message.tokens&.server_tool_use&.fetch("web_search_requests", nil) ||
      message.server_tool_calls.count { |call| SEARCHES.include?(call.type) }
    cost = message.cost.total
    create!(user_id: turn.user_id, turn:, model_id: turn.model_id, searches:,
      input_tokens: message.tokens&.input, output_tokens: message.tokens&.output,
      cost_micros: cost && (cost * 1_000_000).round + searches * SEARCH_MICROS)
  end
end
