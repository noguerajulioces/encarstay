require "test_helper"

class CalendarSourceTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  setup do
    @source = calendar_sources(:lago_airbnb)
    @property = @source.property
  end

  test "imports events from the feed, upserting by uid" do
    @source.import_from(ical([ [ "e1", "20260810", "20260814" ], [ "e2", "20260901", "20260903" ] ]))

    assert_equal 2, @source.external_events.count
    event = @source.external_events.find_by(uid: "e1")
    assert_equal Date.new(2026, 8, 10), event.starts_on
    assert_equal Date.new(2026, 8, 14), event.ends_on
  end

  test "updates an event whose dates changed" do
    @source.import_from(ical([ [ "e1", "20260810", "20260814" ] ]))
    @source.import_from(ical([ [ "e1", "20260811", "20260815" ] ]))

    assert_equal 1, @source.external_events.count
    assert_equal Date.new(2026, 8, 11), @source.external_events.first.starts_on
  end

  test "deletes events that vanished from the feed (upstream cancellation)" do
    @source.import_from(ical([ [ "e1", "20260810", "20260814" ], [ "e2", "20260901", "20260903" ] ]))
    @source.import_from(ical([ [ "e1", "20260810", "20260814" ] ]))

    assert_equal [ "e1" ], @source.external_events.pluck(:uid)
  end

  test "an empty feed clears all imported events" do
    @source.import_from(ical([ [ "e1", "20260810", "20260814" ] ]))
    @source.import_from(ical([]))
    assert_equal 0, @source.external_events.count
  end

  test "alerts on a collision with a direct booking" do
    @property.book!(check_in: Date.new(2026, 8, 10), check_out: Date.new(2026, 8, 14),
      guests_count: 2, guest_name: "Ana", guest_email: "ana@example.com")

    assert_enqueued_emails 1 do
      @source.import_from(ical([ [ "e1", "20260812", "20260816" ] ]))
    end
  end

  test "does not alert when the imported event does not overlap a booking" do
    @property.book!(check_in: Date.new(2026, 8, 10), check_out: Date.new(2026, 8, 14),
      guests_count: 2, guest_name: "Ana", guest_email: "ana@example.com")

    assert_no_enqueued_emails do
      @source.import_from(ical([ [ "e1", "20260814", "20260816" ] ]))
    end
  end

  test "an incomplete feed cannot replace the last good snapshot" do
    @source.import_from(ical([ [ "e1", "20260810", "20260814" ] ]))
    assert_raises(ArgumentError) { @source.import_from(ical([ [ "e2", "20260811", "20260815" ] ]).sub("UID:e2", "UID:")) }
    assert_equal "e1", @source.external_events.sole.uid
    @source.import_from(ical([]))
    assert_empty @source.external_events
  end

  test "truncated, ambiguous and inverted feeds preserve the last good snapshot" do
    @source.import_from(ical([ [ "current", "20260810", "20260814" ] ]))
    feed = ical([ [ "new", "20260901", "20260903" ] ])
    [
      feed.split("BEGIN:VEVENT").first, feed.split("END:VEVENT").first,
      feed.sub("END:VEVENT", ""), feed.sub("END:VCALENDAR", ""),
      feed.sub("20260903", "20260831"), feed.gsub(/^UID:.*$/, ""),
      ical([ [ "new", "20260901", "20260903" ], [ "new", "20260905", "20260907" ] ])
    ].each do |broken|
      assert_raises(ArgumentError) { @source.import_from(broken) }
      assert_equal "current", @source.external_events.sole.uid
    end
  end

  test "a cancelled event is removed even if the provider leaves it in the calendar" do
    feed = ical([ [ "first", "20260901", "20260903" ] ])
    @source.import_from(feed)
    @source.import_from(feed.sub("SUMMARY:", "STATUS:CANCELLED\r\nSUMMARY:"))
    assert_empty @source.external_events
  end

  test "a slow response cannot apply a previous calendar to a different listing" do
    @source.define_singleton_method(:fetch_ical) do
      CalendarSource.find(id).update!(ical_url: "https://www.airbnb.com/calendar/ical/1234.ics")
      "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nEND:VCALENDAR\r\n"
    end
    @source.import_from(ical([ [ "current", "20260810", "20260814" ] ]))
    @source.import!
    assert_equal "current", @source.external_events.sole.uid
    assert_nil @source.reload.last_synced_at
  end

  test "a failed download disables personalization without changing the last good import" do
    feed = ical([ [ "current", "20260810", "20260814" ] ])
    @source.define_singleton_method(:fetch_ical) { feed }
    @source.import!
    assert_predicate @source.reload, :current_for_display?
    last_success = @source.last_synced_at
    feed = feed.split("END:VEVENT").first
    travel 1.minute
    assert_raises(ArgumentError) { @source.import! }
    refute_predicate @source.reload, :current_for_display?
    assert_equal last_success, @source.last_synced_at
    assert_equal "current", @source.external_events.sole.uid
  end

  private
    def ical(events)
      lines = [ "BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Test//EN" ]
      events.each do |uid, starts, ends|
        lines += [ "BEGIN:VEVENT", "UID:#{uid}", "DTSTART;VALUE=DATE:#{starts}", "DTEND;VALUE=DATE:#{ends}", "SUMMARY:Reserved", "END:VEVENT" ]
      end
      lines << "END:VCALENDAR"
      lines.join("\r\n")
    end
end
