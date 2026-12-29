require "test_helper"

class GmailConnectionTest < ActiveSupport::TestCase
  setup do
    @link = GmailConnection.create!(refresh_token: "demo_test_token")
    @message = AirbnbMailbox::Message.new("Reservación confirmada - Ana López llega el 23 ene.", <<~BODY, Time.zone.local(2026, 12, 20))
      https://www.airbnb.com.py/rooms/123
      Llegada Salida sáb, 23 de ene de 2027 lun, 25 de ene de 2027 2:00 p.m. 10:00 a.m.
      HUÉSPEDES 2 adultos CÓDIGO DE CONFIRMACIÓN HM12345678
    BODY
  end

  test "only an encrypted token is persisted and a disconnect removes imported names" do
    refute_includes @link.reload.attributes.values, "demo_test_token"
    assert_equal "demo_test_token", @link.refresh_token
    travel_to Time.zone.local(2026, 12, 20) do
      @link.import_page!(mailbox: mailbox([ @message ]))
      assert_equal "Ana", AirbnbReservation.sole.first_name
      assert_equal "Ana López", AirbnbGuestName.sole.name
      travel 60.days
      AirbnbReservation.prune!
      assert_empty AirbnbReservation.all
      assert_equal "Ana López", AirbnbGuestName.sole.name
      @link.disconnect!
      assert_empty AirbnbGuestName.all
      assert_empty AirbnbReservation.all
      assert_empty GmailConnection.all
    end
  end

  test "a partial scan resumes without marking an incomplete feed fresh, repeated pages are safe" do
    travel_to Time.zone.local(2026, 12, 21) do
      first = mailbox([ @message ], "next")
      assert @link.import_page!(mailbox: first)
      refute GmailConnection.fresh?
      second = mailbox([ @message ])
      refute @link.import_page!(mailbox: second)
      assert_equal "next", second.token
      assert_equal first.since, second.since
      assert GmailConnection.fresh?
      assert_equal 1, AirbnbReservation.count
      assert_nil @link.page_token
      travel 5.minutes
      third = mailbox([])
      @link.import_page!(mailbox: third)
      assert_operator third.since, :>, second.since
    end
  end

  test "a failed read leaves the last successful watermark intact and stops personal greetings" do
    @link.update!(synced_at: 2.minutes.ago)
    before = @link.reload.synced_at
    api = Object.new
    def api.page(**)
      raise AirbnbMailbox::Error
    end
    assert_raises(AirbnbMailbox::Error) { @link.import_page!(mailbox: api) }
    assert_equal before, @link.reload.synced_at
    refute GmailConnection.fresh?
    @link.import_page!(mailbox: mailbox([]))
    assert GmailConnection.fresh?
  end

  test "a bad template is flagged without storing message text" do
    @link.import_page!(mailbox: mailbox([ @message.with(body: "private message") ]))
    assert_equal 1, @link.unrecognized
    assert_empty AirbnbReservation.all
    refute_includes @link.attributes.values, "private message"
  end

  test "a temporary outage preserves the next page and the original query window" do
    first = mailbox([], "next")
    assert @link.import_page!(mailbox: first)
    api = Object.new
    def api.page(**)
      raise AirbnbMailbox::TemporaryError
    end
    assert_raises(AirbnbMailbox::TemporaryError) { @link.import_page!(mailbox: api) }
    assert @link.reload.failed_at
    refute GmailConnection.fresh?

    travel 1.minute
    last = mailbox([])
    refute @link.import_page!(mailbox: last)
    assert_equal "next", last.token
    assert_equal first.since.to_i, last.since.to_i
    assert GmailConnection.fresh?
  end

  private
    def mailbox(messages, token = nil)
      Struct.new(:result, :since, :token) do
        def page(since:, page_token:)
          self.since = since
          self.token = page_token
          result
        end
      end.new(AirbnbMailbox::Page.new(messages, token))
    end
end
