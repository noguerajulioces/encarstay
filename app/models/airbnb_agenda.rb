class AirbnbAgenda
  Movement = Data.define(:day, :time, :direction, :property, :first_name, :stale)
  Turnover = Data.define(:day, :property, :departure, :arrival)

  def initialize(properties, days)
    @days = days
    @properties = properties
    sources = properties.filter_map(&:airbnb_source)
    @homes = sources.to_h { |source| [ source.id, source.property ] }
    @current = sources.select(&:current_for_display?).map(&:id).to_set
    @events = ExternalEvent.where(calendar_source_id: @homes.keys, starts_on: ..days.last, ends_on: days.first..)
      .includes(calendar_source: :property).to_a
  end

  def nights
    grid = @properties.to_h { |home| [ home.id, Hash.new(:unknown) ] }
    @current.each { |id| grid.fetch(@homes.fetch(id).id).default = :empty }
    Block.where(property_id: grid.keys).overlapping(@days.first, @days.last + 1).each do |block|
      nights_in_window(block).each { |day| grid[block.property_id][day] = :maintenance }
    end
    @events.each do |event|
      row = grid.fetch(@homes.fetch(event.calendar_source_id).id)
      state = event.airbnb_stay? ? :stay : :blocked
      nights_in_window(event).each do |day|
        row[day] = state unless row[day] == :stay || (state == :blocked && row[day] == :maintenance)
      end
    end
    grid
  end

  def movements
    @movements ||= @events.flat_map do |event|
      next [] unless event.airbnb_stay?
      next [] unless @days.cover?(event.starts_on) || @days.cover?(event.ends_on)

      home = @homes.fetch(event.calendar_source_id)
      guest = event.airbnb_reservation
      stale = !@current.include?(event.calendar_source_id)
      [
        Movement.new(event.starts_on, guest&.arrival_time || home.arrival_time, :arrival, home, guest&.first_name, stale),
        Movement.new(event.ends_on, guest&.departure_time || home.departure_time, :departure, home, guest&.first_name, stale)
      ].select { |movement| @days.cover?(movement.day) }
    end.sort_by { |item| [ item.day, item.time, item.direction == :departure ? 0 : 1, item.property.name ] }
  end

  def today
    return {} if @current.empty?

    totals = movements.select { |item| item.day.today? && !item.stale }.map(&:direction).tally
    occupied = @events.filter_map do |event|
      next unless @current.include?(event.calendar_source_id) && event.airbnb_stay?
      event.calendar_source_id if event.starts_on <= Date.current && event.ends_on > Date.current
    end
    { arrival: totals.fetch(:arrival, 0), departure: totals.fetch(:departure, 0), occupied: occupied.uniq.size }
  end

  def turnovers
    @turnovers ||= movements.reject(&:stale).group_by { |item| [ item.day, item.property ] }.filter_map do |(day, home), entries|
      next unless entries.size == 2

      arrival = entries.find { |item| item.direction == :arrival }
      departure = entries.find { |item| item.direction == :departure }
      Turnover.new(day, home, departure.time, arrival.time) if arrival && departure
    end
  end

  def connected?
    @homes.any?
  end

  def synced
    @current.size
  end

  private
    def nights_in_window(record)
      [ record.starts_on, @days.first ].max...[ record.ends_on, @days.last + 1 ].min
    end
end
