class Admin::IncomeController < Admin::BaseController
  TABS = { "homes" => "Por propiedad", "people" => "Por propietario", "stays" => "Reservas",
    "payouts" => "Cobros", "review" => "Revisar" }.freeze

  def show
    @ledger = AirbnbLedger.latest
    if @ledger && params[:tab].blank? && params[:configure].blank? && params[:period].blank? && params[:code].blank?
      @connection = GmailConnection.first
      @statement_available = AirbnbStatement.exists?
      @income = PropertyIncomeReport.new(@ledger, listing: params[:listing], year: params[:year])
      return render :by_property
    end
    @statement = AirbnbStatement.order(ends_on: :desc, issued_on: :desc).first
    if params[:tab] == "ledger" && @ledger
      @lines = @ledger.lines
      @years = @lines.map { |line| line["date"].first(4) }.uniq.sort
      @listings = @lines.group_by { |line| line["listing"] }.sort_by { |_, rows| -@ledger.combined(rows) }.to_h
      @listing = params[:listing].presence_in(@listings.keys)
      @year = params[:year].presence_in(@years)
      rows = @listings.fetch(@listing, @lines)
      rows = rows.select { |line| line["date"].start_with?(@year) } if @year
      @pages = (rows.size / 15.0).ceil
      @page = params[:page].to_i.clamp(1, [ @pages, 1 ].max)
      @items = rows.slice((@page - 1) * 15, 15)
      return render :ledger
    end
    if params[:tab] == "statement" && @statement
      @statement = AirbnbStatement.find_by(id: params[:report]) || @statement if params[:report].present?
      @payments = @statement.payouts_by_month
      return render :statement
    end
    @connection = GmailConnection.first
    @properties = Property.alphabetically.includes(:calendar_sources, :airbnb_cover_attachment, photos: :image_attachment).to_a
    @report = AirbnbIncomeReport.new(@properties)
    @tab = TABS.key?(params[:tab]) ? params[:tab] : "homes"
    dates = @report.stays.map(&:date) + @report.payouts.map { |p| sent_date(p) } + @report.issues.map { |e| e.received_at.to_date } + [ Date.current ]
    @months = dates.map { |d| d.strftime("%Y-%m") }.uniq.sort.reverse
    @years = dates.map { |d| d.year.to_s }.uniq.sort.reverse
    @period = (@months + @years + [ "all" ]).include?(params[:period]) ? params[:period] : Date.current.strftime("%Y-%m")
    @owner = params[:owner].presence_in(Property::RECIPIENTS)
    @home = @properties.find { |h| h.id.to_s == params[:home] }
    @options = { period: @period, tab: @tab, owner: @owner, home: @home&.id }.compact
    @stays = @report.stays.select { |s| in_period?(s.date) }
    @valid = @stays.reject(&:reason)
    @ready = @valid.select(&:allocatable?)
    @review = @stays.select(&:reason)
    @net = @valid.sum(&:net)
    @unassigned = @net - @ready.sum(&:net)
    @detail = @report.stays.find { |s| s.code == params[:code] }
    @issues = @report.issues.select { |e| in_period?(e.received_at.to_date) }
    @items = case @tab
    when "stays" then @stays.select { |s| !@home || s.property == @home }
    when "review" then @review + @issues
    when "payouts" then @report.payouts.reverse.select { |p| in_period?(sent_date(p)) }
    else []
    end
    @pages = [ 1, @items.size.ceildiv(15) ].max
    @page = params[:page].to_s.to_i.clamp(1, @pages)
    @items = @items.slice((@page - 1) * 15, 15)
  end

  def update
    settings = params.require(:properties)
    Property.transaction do
      settings.each_pair do |id, fields|
        home = Property.find_by!(id: id)
        home.update!(income_owner: fields.require(:income_owner), cleaning_recipient: fields.require(:cleaning_recipient))
      end
    end
    redirect_to admin_income_path(period: params[:period]), notice: "Reparto actualizado.", status: :see_other
  rescue ActiveRecord::RecordInvalid, ActionController::ParameterMissing
    redirect_to admin_income_path(configure: 1), alert: "Elegí ambos destinatarios para cada propiedad.", status: :see_other
  end

  private
    def sent_date(payment)
      payment["sent_on"]&.to_date || payment["received_at"].to_date
    end

    def in_period?(date)
      @period == "all" || date.strftime("%Y-%m").start_with?(@period)
    end
end
