require "test_helper"
require "active_support/testing/constant_stubbing"

class AirbnbToTvTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::ConstantStubbing

  class TestAuthorization < GmailAuthorization
    def initialize
      super(client_id: "test-app", client_secret: "test-only")
    end
  end

  class Google
    Reply = Data.define(:code, :body)

    attr_accessor :subject, :next_page_token, :rate_limited
    attr_reader :queries

    def initialize
      @queries = []
      @subject = "Reservación confirmada - Noemí López llega el 12 de feb."
    end

    def start(host, port, **options)
      raise unless port == 443 && options[:use_ssl] && %w[ oauth2.googleapis.com gmail.googleapis.com ].include?(host)
      yield self
    end

    def post(path, body, _headers)
      raise unless path == "/token"
      params = URI.decode_www_form(body).to_h
      case params.fetch("grant_type")
      when "authorization_code"
        raise unless params.fetch("code") == "test-grant"
        Reply.new("200", { scope: GmailAuthorization::SCOPE, refresh_token: "token-test" }.to_json)
      when "refresh_token"
        raise unless params.fetch("refresh_token") == "token-test"
        Reply.new("200", { access_token: "access" }.to_json)
      end
    end

    def get(path, headers)
      raise unless headers["Authorization"] == "Bearer access"
      url = URI(path)
      if url.path.end_with?("/messages")
        @queries << URI.decode_www_form(url.query).to_h.fetch("q")
        return Reply.new("429", "too many requests") if rate_limited
        Reply.new("200", { messages: [ { id: "one" } ], nextPageToken: next_page_token }.to_json)
      else
        mail = Mail.new
        mail.charset = "UTF-8"
        mail.from = "Airbnb <automated@airbnb.com>"
        mail["Authentication-Results"] = "mx.google.com; dkim=pass header.i=@automated.airbnb.com"
        mail.subject = subject
        mail.body = <<~BODY
          [https://www.airbnb.com.py/rooms/4532]
          Llegada Salida vie, 12 de febrero de 2027 dom, 14 de febrero de 2027
          3:00 p. m. 11:30 a. m. Huéspedes 2 adultos
          Código de confirmación HMA1B2C3D4
          https://www.airbnb.com/hosting/reservations/details/HMA1B2C3D4
        BODY
        payload = { internalDate: (Time.current.to_i * 1000).to_s, raw: Base64.urlsafe_encode64(mail.encoded) }
        Reply.new("200", payload.to_json)
      end
    end
  end

  setup do
    travel_to Time.zone.local(2027, 2, 12, 13, 30)
    @source = calendar_sources(:lago_airbnb)
    @source.update!(ical_url: "https://www.airbnb.com/calendar/ical/4532.ics?s=test")
    @google = Google.new
    @admin = open_session
    @admin.post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    get tv_path
    Screen.pair!(code: Screen.sole.pairing_code, property: @source.property, label: "TV Sala")
  end

  test "a verified confirmation needs a matching calendar, then a cancellation clears the TV before iCal catches up" do
    stub_const(Object, :GmailAuthorization, TestAuthorization) do
      stub_const(Net, :HTTP, @google) do
        state = request_consent
        assert_no_difference "Booking.count" do
          perform_enqueued_jobs(only: SyncAirbnbEmailsJob) do
            @admin.get admin_gmail_callback_path, params: { code: "test-grant", state: }
          end
        end
        assert_equal 1, @google.queries.size
        assert_equal "Noemí", AirbnbReservation.sole.first_name
        get tv_path
        assert_select "[data-private]", 0

        @source.import_from(<<~ICAL)
          BEGIN:VCALENDAR
          VERSION:2.0
          PRODID:-//Encar//ES
          BEGIN:VEVENT
          UID:example
          DTSTART;VALUE=DATE:20270212
          DTEND;VALUE=DATE:20270214
          SUMMARY:Reserved
          DESCRIPTION:Reservation URL: https://www.airbnb.com/hosting/reservations/details/HMA1B2C3D4
          END:VEVENT
          END:VCALENDAR
        ICAL
        @source.update!(last_synced_at: Time.current, last_status: "ok")
        get tv_path
        assert_select "h1 [data-private]", /Noemí/
        assert_includes response.body, "11:30"
        %w[ López HMA1B2C3D4 token-test ].each { |private_value| refute_includes response.body, private_value }
        get tv_status_path
        personalized = response.parsed_body["version"]
        refute_includes response.body, "Noemí"

        travel 5.minutes
        @google.subject = "Cancelada: reservación HMA1B2C3D4"
        SyncAirbnbEmailsJob.perform_now
        assert_nil AirbnbReservation.sole.first_name
        assert_equal 1, @source.external_events.count
        get tv_status_path
        refute_equal personalized, response.parsed_body["version"]
        get tv_path
        assert_select "[data-private]", 0
        assert_select "a.scan", 1
      end
    end
  end

  test "a multi-page import paces requests even when the scheduled sync overlaps it" do
    stub_const(Object, :GmailAuthorization, TestAuthorization) do
      stub_const(Net, :HTTP, @google) do
        GmailConnection.create!(refresh_token: "token-test")
        @google.next_page_token = "second"
        assert_enqueued_with(job: SyncAirbnbEmailsJob, at: 30.seconds.from_now) do
          SyncAirbnbEmailsJob.perform_now
        end
        refute GmailConnection.fresh?
        travel 15.seconds
        SyncAirbnbEmailsJob.perform_now
        assert_equal 1, @google.queries.size
        @google.next_page_token = nil
        travel 15.seconds
        perform_enqueued_jobs(only: SyncAirbnbEmailsJob, at: Time.current)
        assert_equal 2, @google.queries.size
        assert_equal 1, AirbnbReservation.count
        assert GmailConnection.fresh?
      end
    end
  end

  test "the worker backs off when Gmail throttles it and recovers on the next attempt" do
    stub_const(Object, :GmailAuthorization, TestAuthorization) do
      stub_const(Net, :HTTP, @google) do
        GmailConnection.create!(refresh_token: "token-test")
        @google.rate_limited = true
        retry_window = 1.minute.from_now..70.seconds.from_now
        assert_enqueued_with(job: SyncAirbnbEmailsJob, at: ->(time) { retry_window.cover?(time) }) do
          SyncAirbnbEmailsJob.perform_now
        end
        assert_empty AirbnbReservation.all
        refute GmailConnection.fresh?
        @google.rate_limited = false
        travel 70.seconds
        perform_enqueued_jobs(only: SyncAirbnbEmailsJob, at: Time.current)
        assert_equal 1, AirbnbReservation.count
        assert GmailConnection.fresh?
      end
    end
  end

  test "expired and reused Google callbacks cannot connect a mailbox" do
    stub_const(Object, :GmailAuthorization, TestAuthorization) do
      stub_const(Net, :HTTP, @google) do
        state = request_consent
        travel 11.minutes
        @admin.get admin_gmail_callback_path, params: { code: "test-grant", state: }
        assert_empty GmailConnection.all
        fresh = request_consent
        @admin.get admin_gmail_callback_path, params: { code: "test-grant", state: "another-browser" }
        @admin.get admin_gmail_callback_path, params: { code: "test-grant", state: fresh }
        assert_empty GmailConnection.all
      end
    end
  end

  private
    def request_consent
      @admin.post admin_gmail_path
      target = URI(@admin.response.location)
      assert_equal "https", target.scheme
      assert_equal "accounts.google.com", target.host
      assert_equal "/o/oauth2/v2/auth", target.path
      query = URI.decode_www_form(target.query).to_h
      assert_equal admin_gmail_callback_url, query.fetch("redirect_uri")
      query.fetch("state")
    end
end
