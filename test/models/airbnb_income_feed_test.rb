require "test_helper"

class AirbnbIncomeFeedTest < ActiveSupport::TestCase
  setup do
    @gmail = GmailConnection.create!(refresh_token: "sample")
    @cutoff = Date.new(2026, 12, 28)
    @ledger = AirbnbLedger.new(ends_on: @cutoff, payments: [ { "lines" => [
      { "listing" => "Casa", "kind" => "Reserva", "date" => @cutoff.iso8601, "amount" => 6000, "gross" => 7000, "cleaning" => 1000, "service" => 1000, "code" => "OLD" },
      { "listing" => "Casa", "kind" => AirbnbLedger::COHOST, "date" => @cutoff.iso8601, "amount" => -5000, "code" => "OLD" }
    ] } ])
    @time = @cutoff.in_time_zone + 1.day
    booking("OLD", 15000)
  end

  test "late payment in CSV, same reservation on two payouts, duplicate reference and later adjustment" do
    payout("historic", [ line("OLD", 6000) ], date: @cutoff)
    assert_equal 6000, report.net
    assert_equal 9000, report.expected
    payout("next", [ line("OLD", 9000), line("OLD", -7000, "cohost") ])
    payout("next", [ line("OLD", 9000), line("OLD", -7000, "cohost") ])
    assert_equal 15000, report.net
    assert_equal 0, report.expected
    event("cancelled", code: "OLD")
    payout("refund", [ line("OLD", -2500, "adjustment") ], date: Date.new(2027, 1, 2))
    assert_equal 12500, report.net
    assert_equal({ "2026" => 15000, "2027" => -2500 }, report.annual)
    assert_equal(-2500, report(year: "2027").net)
    assert_equal 6000, @ledger.combined
  end

  test "modifications without amounts suspend the forecast and cancellation never reverses paid amounts" do
    event("updated", code: "OLD")
    assert_equal 0, report.expected
    assert_equal "OLD", report.pending.sole["code"]
    assert_empty report.issues
    event("updated", code: "OLD", net: 20000)
    assert_equal 14000, report.expected
    event("cancelled", code: "OLD")
    assert_equal 6000, report.net
    assert_equal 0, report.expected
  end

  test "grouped payments, future stay and no matching property" do
    properties(:lago).update!(airbnb_public_url: "https://www.airbnb.com/rooms/678")
    booking("NEW", 12000, "678", Date.new(2027, 1, 5))
    home = properties(:lago).name
    assert_equal 12000, report(listing: home, year: "2027").expected
    assert_equal 0, report(listing: home).net
    payout("mixed", [ line("OLD", 9000), line("NEW", 4000, "rent", "678"), line("OTHER", 3000, "rent", "333") ])
    assert_equal 15000, report(listing: "Casa").net
    assert_equal 4000, report(listing: home).net
    assert_equal 8000, report(listing: home).expected
    assert_equal [ "Anuncio sin identificar" ], report.issues.pluck(:reason)
  end

  test "missing breakdown can be resolved, bad total and ambiguous overlaps stay out of net" do
    event("unmatched", reference: "ref", total: 9000)
    assert_includes report.issues.pluck(:reason), "Aviso sin desglose verificable"
    payout("ref", [ line("OLD", 9000) ])
    assert_empty report.issues
    payout("other", [ line("OLD", 4000) ], date: @cutoff)
    event("payout", reference: "bad", sent_on: @cutoff.next_day, lines: [ line("OLD", 300) ], total: 1)
    payout("unclear", [ line("OLD", 1000, "unknown") ])
    assert_equal 15000, report.net
    assert_equal 3, report.issues.size
  end

  test "identical lines within a payment and equal installments with distinct references are kept" do
    payout("first", [ line("OLD", 3000), line("OLD", 3000) ])
    payout("second", [ line("OLD", 3000) ])
    assert_equal 15000, report.net
    assert_equal 3, report.payments.size
    assert_equal 0, report.expected
  end

  test "an overdue forecast is flagged until a payment arrives" do
    travel_to @cutoff + 6.days do
      assert report.forecasts.sole["overdue"]
      payout("late", [ line("OLD", 9000) ])
      assert_empty report.forecasts
      assert_empty report.issues
    end
  end

  test "conflicting references and ambiguous property ids require review" do
    payout("conflict", [ line("OLD", 9000) ])
    payout("conflict", [ line("OLD", 8000) ])
    assert_equal 6000, report.net
    assert_includes report.issues.pluck(:reason), "Referencia con datos diferentes"
    payout("other", [ line("OLD", 9000, "rent", "999") ])
    assert_equal 6000, report.net
    assert_includes report.issues.pluck(:reason), "Anuncio sin identificar"
  end

  test "a payment without a reference cannot duplicate a referenced copy" do
    payout(nil, [ line("OLD", 9000) ])
    payout("known", [ line("OLD", 9000) ])
    assert_equal 15000, report.net
    assert_includes report.issues.pluck(:reason), "Posible pago repetido sin referencia"
  end

  test "only a verified later rent payment clears the change for that reservation" do
    event("updated", code: "OLD")
    payout("adjustment", [ line("OLD", 300, "adjustment") ])
    payout("unrelated", [ line("OTHER", 1000) ])
    event("unmatched", total: 9500)
    assert_equal "OLD", report.pending.sole["code"]
    assert_equal 0, report.expected
    payout("paid", [ line("OLD", 9500) ])
    payout("paid", [ line("OLD", 9500) ])
    assert_empty report.pending
    assert_equal 16800, report.net
    event("updated", code: "OLD")
    assert_equal 1, report.pending.size
    event("cancelled", code: "OLD")
    assert_empty report.pending
  end

  test "pending stays appear on their own property in the original arrival year only" do
    home = properties(:lago)
    home.update!(airbnb_public_url: "https://www.airbnb.com/rooms/678")
    booking("FUTURE", 9000, "678", Date.new(2027, 1, 10))
    event("updated", code: "FUTURE")
    assert_empty report(listing: "Casa").pending
    assert_empty report(year: "2026").pending
    selected = report(listing: home.name, year: "2027")
    assert_equal "FUTURE", selected.pending.sole["code"]
    assert_equal 0, selected.net
    assert_equal 0, selected.expected
  end

  private
    def report(**options)
      PropertyIncomeReport.new(@ledger, **options)
    end

    def event(kind, **details)
      @time += 1.minute
      AirbnbIncomeEvent.create!(gmail_connection: @gmail, message_id: @time.to_i.to_s, received_at: @time, kind:, details:)
    end

    def booking(code, net, listing_id = "123", starts_on = @cutoff)
      event("confirmed", code:, net:, listing_id:, starts_on:, ends_on: starts_on + 5.days)
    end

    def line(code, amount, type = "rent", listing_id = "123")
      { code:, amount:, type:, listing_id: }
    end

    def payout(reference, lines, date: @cutoff.next_day)
      event("payout", reference:, lines:, sent_on: date, total: lines.sum { |row| row[:amount] })
    end
end
