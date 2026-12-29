class Harness::Conversation < ApplicationRecord
  class Busy < StandardError; end

  self.filter_attributes += [ :title ]

  belongs_to :user
  has_many :turns
  has_many :proposals, through: :turns

  def ask!(bot:, prompt:, request_id:, reference: {})
    raise ActiveRecord::RecordNotFound unless bot.user_id == user_id

    transaction(requires_new: true) do
      update!(title: prompt.to_s.squish.truncate(80)) if new_record?
      turns.create!(user:, prompt:, request_id:, reference:, bot_key: bot.key,
        bot_name: bot.name, role: bot.role, instructions: bot.instructions)
    end
  rescue ActiveRecord::RecordNotUnique
    Harness::Turn.find_by(user_id:, request_id:) || raise(Busy)
  end

  def active_turn
    turns.find_by(status: %i[ queued running ])
  end
end
