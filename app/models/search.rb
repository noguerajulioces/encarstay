# Parses the public dates+guests form that feeds the /properties comparator.
# A plain form object — no table behind it.
class Search
  include ActiveModel::Model
  include ActiveModel::Attributes

  attribute :check_in, :date
  attribute :check_out, :date
  attribute :guests, :integer

  def valid_range?
    check_in.present? && check_out.present? && check_in >= Date.current && check_out > check_in
  end

  def nights
    valid_range? ? (check_out - check_in).to_i : 0
  end

  def trip_params
    { check_in: check_in, check_out: check_out, guests: guests }.compact
  end

  def fits?(property)
    guests.to_i <= property.capacity
  end

  def airbnb_params(capacity)
    query = {}
    if valid_range?
      query[:check_in] = check_in.iso8601
      query[:check_out] = check_out.iso8601
    end
    query[:adults] = guests if guests.to_i.between?(1, capacity)
    query
  end
end
