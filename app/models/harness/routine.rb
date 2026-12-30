class Harness::Routine < ApplicationRecord
  EVERY_DAY = (1..7).to_a.freeze

  belongs_to :user
  belongs_to :bot
  has_many :turns

  scope :alphabetically, -> { order(:name, :id) }
  scope :due, -> { where(paused_at: nil, next_run_at: ..Time.current) }

  normalizes :name, :prompt, with: ->(text) { text.strip }
  normalizes :days, with: ->(days) { EVERY_DAY & Array(days).map(&:to_i) }

  validates :name, presence: true, length: { maximum: 60, too_long: "no puede superar los %{count} caracteres" }
  validates :prompt, presence: true, length: { maximum: 4000, too_long: "no puede superar los %{count} caracteres" }
  validates :days, presence: { message: "no puede quedar vacío. Elegí al menos uno." }
  validates :hour, inclusion: { in: 0..23 }
  validate :usable_bot, if: -> { bot && (bot.new_record? || will_save_change_to_bot_id?) }

  before_save :schedule_next_run, if: -> { will_save_change_to_days? || will_save_change_to_hour? }

  def self.start_due
    due.find_each do |routine|
      routine.start_due!
    rescue StandardError => error
      Rails.logger.error("Harness::Routine #{routine.id} did not start (#{error.class})")
    end
  end

  def start_due!
    with_lock do
      next if paused? || next_run_at.future? || blocker

      ask!(Digest::UUID.uuid_v5(Digest::UUID::URL_NAMESPACE, "harness-routine/#{id}/#{next_run_at.to_i}"))
      schedule_next_run
      save!
    end
  end

  def run_now!
    with_lock { ask!(SecureRandom.uuid) unless working? || blocker }
  end

  def pause!
    update!(paused_at: Time.current) unless paused?
  end

  def resume!
    return unless paused?

    schedule_next_run
    update!(paused_at: nil)
  end

  def paused?
    paused_at?
  end

  # What keeps the run on hold. It starts on the next tick once this is solved.
  def blocker
    if !bot.configured?
      :key
    elsif !Harness::Provider.fetch(bot.credential.provider).priced?(bot.model_id)
      :price
    elsif user.harness_budget.exhausted?
      :budget
    end
  end

  def last_turn
    turns.order(:id).last
  end

  def working?
    turns.exists?(status: %i[ queued running ])
  end

  private
    def ask!(request_id)
      user.harness_conversations.new(title: name).ask!(bot:, prompt:, request_id:, reference:, routine: self)
    end

    def schedule_next_run
      dates = Time.zone.today..7.days.from_now.to_date
      runs = dates.select { |date| days.include?(date.cwday) }.map { |date| date.in_time_zone.change(hour:) }
      self.next_run_at = runs.find(&:future?)
    end

    def reference
      case bot.role
      when "writing" then (event = next_event) ? Harness::Reference.from_event(event) : {}
      when "seo" then (post = next_draft) ? Harness::Reference.from_post(post) : {}
      else {}
      end
    end

    def next_event
      covered = Harness::Turn.where(role: "writing").where.not(status: :failed).pluck(:reference).pluck("event_id")
      GuideEntry.events.published.upcoming.where.not(id: covered.compact).first
    end

    def next_draft
      reviewed = Harness::Turn.where(role: "seo").where.not(status: :failed).pluck(:reference)
        .map { |reference| reference.values_at("post_id", "post_version") }
      drafts = Post.where(published: false).where("COALESCE(excerpt_es, '') = '' OR COALESCE(meta_description_es, '') = ''")
      drafts.order(:id).find { |post| reviewed.exclude?([ post.id, post.updated_at.utc.iso8601(6) ]) }
    end

    def usable_bot
      if bot.user_id != user_id || !Harness::Proposal::KINDS.key?(bot.role)
        errors.add(:bot, "no puede trabajar en tareas. Elegí otro.")
      elsif blocker == :key
        errors.add(:bot, "no tiene clave. Configurala para usarlo.")
      elsif blocker == :price
        errors.add(:bot, "usa un modelo sin precio conocido. Elegí otro modelo para poder cuidar tu tope.")
      end
    end
end
