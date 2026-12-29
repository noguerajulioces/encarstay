class PropertyIncomeReport
  attr_reader :years, :year, :listing, :totals, :annual, :net, :gross, :cleaning, :service,
    :adjustments, :difference, :forecasts, :pending, :expected, :payments, :issues, :history_net

  def initialize(ledger, listing: nil, year: nil)
    feed = AirbnbIncomeFeed.new(ledger)
    @issues = feed.issues.sort_by { |issue| issue[:date] }.reverse
    history = ledger.lines.reject { |line| line["kind"] == AirbnbLedger::COHOST }
    realized = history + feed.payments
    upcoming = feed.forecasts + feed.pending
    @years = (realized + upcoming).map { |line| line["date"].first(4) }.uniq.sort
    @year = year.presence_in(years)
    groups = period(realized).group_by { |line| line["listing"] }
    period(upcoming).each { |row| groups[row["listing"]] ||= [] }
    @totals = groups.transform_values { |lines| ledger.combined(lines) }.sort_by { |name, value| [ -value, name ] }.to_h
    @listing = listing.presence_in(totals.keys) || totals.keys.first
    return unless @listing

    @annual = for_listing(realized).group_by { |row| row["date"].first(4) }.transform_values { |rows| ledger.combined(rows) }
    for_listing(upcoming).each { |row| @annual[row["date"].first(4)] ||= 0 }
    @net = totals.fetch(@listing)
    @forecasts = for_listing(period(feed.forecasts)).sort_by { |row| row["date"] }
    @pending = for_listing(period(feed.pending)).sort_by { |row| row["date"] }
    @expected = ledger.combined(@forecasts)
    @payments = for_listing(period(feed.payments)).sort_by { |row| row["date"] }.reverse
    past = for_listing(period(history))
    @history_net = ledger.combined(past)
    reservations, events = past.partition { |line| line["kind"] == "Reserva" }
    @gross = reservations.sum { |line| line["gross"] }
    @cleaning = reservations.sum { |line| line["cleaning"] }
    @service = reservations.sum { |line| line["service"] }
    @adjustments = events.sort_by { |line| line["date"] }.reverse
    @difference = history_net - (gross - service + ledger.combined(events))
  end

  private
    def period(rows)
      year ? rows.select { |row| row["date"].start_with?(year) } : rows
    end

    def for_listing(rows)
      rows.select { |row| row["listing"] == listing }
    end
end
