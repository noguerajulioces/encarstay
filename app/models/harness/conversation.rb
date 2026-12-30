class Harness::Conversation < ApplicationRecord
  class Busy < StandardError; end
  class ConfigurationError < StandardError; end

  self.filter_attributes += [ :title ]

  belongs_to :user
  has_many :turns
  has_many :proposals, through: :turns

  scope :started_by_hand, -> { where.not(id: Harness::Turn.scheduled.select(:conversation_id)) }

  def ask!(bot:, prompt:, request_id:, reference: {}, expected_route: bot.route_token, routine: nil)
    raise ActiveRecord::RecordNotFound unless bot.user_id == user_id

    transaction(requires_new: true) do
      previous = Harness::Turn.find_by(user_id:, request_id:)
      next previous if previous

      bot = configured_bot!(bot.id, expected_route)
      active_turn&.expire_if_unroutable! if persisted?
      update!(title: title.presence || prompt.to_s.squish.truncate(80)) if new_record?
      turns.create!(user:, prompt:, request_id:, reference:, routine:, bot_key: bot.key,
        bot_name: bot.name, role: bot.role, instructions: bot.instructions,
        credential: bot.credential, credential_version: bot.credential.lock_version, model_id: bot.model_id)
    end
  rescue ActiveRecord::RecordNotUnique
    Harness::Turn.find_by(user_id:, request_id:) || raise(Busy)
  end

  def active_turn
    turns.find_by(status: %i[ queued running ])
  end

  private
    def configured_bot!(id, expected_route)
      bot = Harness::Bot.uncached { user.harness_bots.includes(:credential).find_by(id:) }
      unless bot&.configured?
        raise ConfigurationError, "Elegí una conexión activa y un modelo compatible con este bot."
      end
      unless bot.route_token == expected_route
        raise ConfigurationError, "La conexión o el modelo cambió. Revisá el destino antes de enviar."
      end
      bot
    end
end
