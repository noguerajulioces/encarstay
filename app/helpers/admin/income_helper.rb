module Admin::IncomeHelper
  def income_usd(cents)
    return "—" if cents.nil?
    number_to_currency(cents.to_d / 100, unit: "", delimiter: ".", separator: ",", precision: 2, format: "%n")
  end

  def income_meter(value, peak)
    width = value.abs * 100.0 / [ peak, 1 ].max
    tag.span(class: "income-meter", aria: { hidden: true }) do
      tag.span(style: "width: #{width}%", class: ("negative" if value.negative?))
    end
  end

  def income_periods
    [ [ "Todo el historial", "all" ] ] + @years.flat_map do |year|
      [ [ "Año #{year}", year ] ] + @months.grep(/\A#{year}-/).map do |month|
        [ l(Date.iso8601("#{month}-01"), format: "%B %Y").capitalize, month ]
      end
    end
  end

  def income_detail_path(code)
    admin_income_path(**@options, page: @page, code:)
  end

  def statement_month_label(statement, month)
    name = l(month, format: "%B").capitalize
    first = statement.starts_on.day if statement.starts_on > month
    last = statement.ends_on.day if statement.ends_on < month.end_of_month
    return "#{name} · día #{first}" if first && first == last
    return "#{name} · del #{first} al #{last}" if first && last
    return "#{name} · desde el #{first}" if first
    return "#{name} · hasta el #{last}" if last
    name
  end

  def income_chart_ticks(totals)
    low = [ totals.min.floor, 0 ].min
    high = [ totals.max.ceil, 0 ].max
    return [ 0 ] if low == high

    interval = (high - low).ceildiv(4)
    unit = 10**(interval.digits.length - 1)
    step = [ 1, 2, 3, 5, 10 ].map { |factor| factor * unit }.find { |value| value >= interval }
    (low.div(step)..high.ceildiv(step)).map { |i| i * step }
  end
end
