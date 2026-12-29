class Harness::Bot < ApplicationRecord
  DEFAULTS = { "research" => "Agenda local", "writing" => "Redacción", "seo" => "SEO y GEO" }.freeze
  ROLES = [ *DEFAULTS.keys, "assistant" ].freeze

  belongs_to :user

  normalizes :name, :instructions, with: ->(text) { text.strip }
  validates :name, presence: true, length: { maximum: 60, too_long: "no puede superar los %{count} caracteres" }
  validates :role, inclusion: { in: ROLES }
  validates :instructions, presence: true, length: { maximum: 4000, too_long: "no puede superar los %{count} caracteres" }

  def self.team_for(user)
    DEFAULTS.map { |role, name| new(user:, role:, name:) } + user.harness_bots.order(:name)
  end

  def key
    persisted? ? id.to_s : role
  end
end
