class User < ApplicationRecord
  has_secure_password

  has_many :harness_bots, class_name: "Harness::Bot"
  has_many :harness_conversations, class_name: "Harness::Conversation"
  has_many :harness_routines, class_name: "Harness::Routine"
  has_many :harness_usages, class_name: "Harness::Usage"
  has_one :harness_budget, class_name: "Harness::Budget"

  normalizes :email, with: ->(email) { email.strip.downcase }

  scope :alphabetically, -> { order(:name, :email) }

  validates :email, presence: true, uniqueness: true
  validates :name, presence: true
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :password_confirmation, presence: true, if: -> { password.present? }

  def harness_budget
    super || Harness::Budget.new(user: self)
  end

  def harness_inbox
    Harness::Proposal.scheduled_for(self).pending
  end

  def removable_by?(user)
    self != user
  end
end
