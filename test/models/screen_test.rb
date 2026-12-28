require "test_helper"

class ScreenTest < ActiveSupport::TestCase
  setup do
    @property = properties(:lago)
    @screen, @token = Screen.issue!
    @code = @screen.pairing_code
  end

  test "only a device's token identifies its screen" do
    other, other_token = Screen.issue!
    assert_match(/\A\d{6}\z/, @code)
    refute_equal @code, other.pairing_code
    refute_includes @screen.reload.attributes.values, @token
    assert_equal @screen, Screen.authenticate(@token)
    assert_equal other, Screen.authenticate(other_token)
    [ nil, "", @code, @screen.token_digest, @token.reverse ].each do |value|
      assert_nil Screen.authenticate(value)
    end
    assert_empty Screen.paired
  end

  test "the pairing code is consumed once, the device token persists until revocation" do
    linked = Screen.pair!(code: @code, property: @property, label: "  Sala  ")
    assert_equal @screen, linked
    assert_equal "Sala", linked.label
    assert_nil linked.pairing_code
    assert_equal linked, Screen.paired.sole
    assert_raises(ActiveRecord::RecordNotFound) do
      Screen.pair!(code: @code, property: properties(:bosque), label: "Otra")
    end
    assert_equal @property, linked.reload.property

    travel 30.days
    Screen.issue!
    assert_not linked.expired?
    assert Screen.authenticate(@token).paired?
    linked.destroy!
    assert_nil Screen.authenticate(@token)
  end

  test "a pending screen expires on the ten minute boundary even if it polls" do
    travel_to @screen.created_at + 9.minutes do
      assert Screen.authenticate(@token)
      @screen.seen!
    end
    travel_to @screen.created_at + 10.minutes, with_usec: true do
      assert @screen.expired?
      assert_nil Screen.authenticate(@token)
      assert_raises(ActiveRecord::RecordNotFound) { Screen.pair!(code: @code, property: @property, label: nil) }
      Screen.issue!
      assert_not Screen.exists?(@screen.id)
    end
  end

  test "invalid submissions leave the pending screen available" do
    [ nil, "", "123", [ @code ], "#{@code}0" ].each do |code|
      assert_raises(ActiveRecord::RecordNotFound) { Screen.pair!(code: code, property: @property, label: nil) }
    end
    assert_raises(ActiveRecord::RecordInvalid) do
      Screen.pair!(code: @code, property: @property, label: "a" * 61)
    end
    properties(:bosque).update!(active: false)
    assert_raises(ActiveRecord::RecordNotFound) do
      Screen.pair!(code: @code, property: properties(:bosque), label: nil)
    end
    assert_not @screen.reload.paired?
    assert_equal @screen, Screen.pair!(code: @code, property: @property, label: "")
  end

  test "heartbeats are throttled and only represent recent contact" do
    freeze_time do
      @screen.seen!
      assert @screen.online?
      first = @screen.reload.last_seen_at
      travel 5.seconds
      @screen.seen!
      assert_equal first, @screen.reload.last_seen_at
      travel 40.seconds
      @screen.seen!
      assert_operator @screen.reload.last_seen_at, :>, first
      travel 91.seconds
      assert_not @screen.online?
    end
  end
end
