class User < ApplicationRecord
  has_secure_password

  has_many :harness_bots, class_name: "Harness::Bot"
  has_many :harness_conversations, class_name: "Harness::Conversation"

  normalizes :email, with: ->(email) { email.strip.downcase }

  scope :alphabetically, -> { order(:name, :email) }

  validates :email, presence: true, uniqueness: true
  validates :name, presence: true
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :password_confirmation, presence: true, if: -> { password.present? }

  def removable_by?(user)
    self != user
  end
end
