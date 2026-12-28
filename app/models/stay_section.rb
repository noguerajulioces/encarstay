class StaySection < ApplicationRecord
  include Translatable
  translates :title, :body
  belongs_to :property

  scope :published, -> { where(published: true) }
  scope :ordered, -> { order(:position, :id) }

  validates :title_es, :body_es, presence: true
  validates :title_es, :title_en, :title_pt, length: { maximum: 80 }
  validates :body_es, :body_en, :body_pt, length: { maximum: 3000 }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  normalizes :link_url, with: ->(url) { url.strip.presence }
  validate :secure_link, if: -> { link_url.present? }

  private
    def secure_link
      uri = URI.parse(link_url)
      return if uri.is_a?(URI::HTTPS) && uri.host.present? && !uri.userinfo
      errors.add(:link_url, "debe ser un enlace HTTPS")
    rescue URI::InvalidURIError
      errors.add(:link_url, "no es válido")
    end
end
