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
end
