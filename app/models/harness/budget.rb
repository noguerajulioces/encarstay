class Harness::Budget < ApplicationRecord
  include Monetizable

  monetize :limit
  belongs_to :user

  validates :limit_cents, numericality: { in: 0..100_000, message: "debe estar entre US$ 0 y US$ 1.000" }

  def spent
    spent_micros / 1_000_000.0
  end

  def exhausted?
    spent_micros >= limit_cents * 10_000
  end

  private
    def spent_micros
      user.harness_usages.where(created_at: Time.current.all_month).sum(:cost_micros)
    end
end
