class Harness::Bot < ApplicationRecord
  DEFAULTS = { "research" => "Agenda local", "writing" => "Redacción", "seo" => "SEO y GEO" }.freeze
  ROLES = [ *DEFAULTS.keys, "assistant" ].freeze

  belongs_to :user
  belongs_to :credential, optional: true
  has_many :routines

  normalizes :name, :instructions, with: ->(text) { text.strip }
  normalizes :model_id, with: ->(value) { value.strip.presence }
  validates :name, presence: true, length: { maximum: 60, too_long: "no puede superar los %{count} caracteres" }
  validates :role, inclusion: { in: ROLES }
  validates :instructions, presence: true, unless: :built_in?
  validates :instructions, length: { maximum: 4000, too_long: "no puede superar los %{count} caracteres" }
  validate :built_in_identity
  validate :compatible_model, if: -> { credential_id || model_id }

  def self.team_for(user)
    saved, custom = user.harness_bots.includes(:credential).order(:name).partition(&:built_in?)
    overrides = saved.index_by(&:role)
    defaults = DEFAULTS.map do |role, name|
      overrides[role] || new(user:, role:, name:, built_in: true, instructions: "")
    end
    defaults + custom
  end

  def key
    built_in? ? role : id.to_s
  end

  def configured?
    credential.present? && credential.supports?(role:, model_id:)
  end

  def searches?
    configured? && credential.searches?(role:, model_id:)
  end

  def route_token
    [ credential.selection_token, model_id ].join(":") if configured?
  end

  private
    def built_in_identity
      if persisted? && (will_save_change_to_built_in? || (built_in? && will_save_change_to_role?))
        errors.add(:base, "No se puede cambiar el tipo de bot.")
      elsif built_in? && DEFAULTS[role] != name
        errors.add(:name, "no corresponde al rol del bot.")
      end
    end

    def compatible_model
      errors.add(:base, "Elegí una conexión activa y un modelo compatible con este bot.") unless configured?
    end
end
