require "test_helper"

class AirbnbMailboxTest < ActiveSupport::TestCase
  class Gmail
    Response = Data.define(:code, :body)
    attr_reader :requests

    def initialize(*responses)
      @responses, @requests = responses, []
    end

    def start(host, port, **options)
      raise unless host == "gmail.googleapis.com" && port == 443 && options[:use_ssl]
      yield self
    end

    def get(path, headers)
      @requests << [ URI(path), headers ]
      response = @responses.shift
      raise response if response.is_a?(Exception)
      return response if response.is_a?(Response)
      Response.new("200", response.to_json)
    end
  end

  AUTH = "mx.google.com;\r\n  dkim=pass header.i=@automated.airbnb.com header.s=s1 header.b=xxx;\r\n  dkim=pass header.i=@sendgrid.info"

  test "requests only relevant mail and reads the next page over authenticated GET" do
    http = Gmail.new({ messages: [ { id: "abc" } ], nextPageToken: "next+" }, gmail_message, {})
    mailbox = AirbnbMailbox.new("access", http: http)
    since = Time.zone.local(2026, 12, 20)
    page = mailbox.page(since: since)
    assert_equal "next+", page.next_page_token
    assert_equal 1, page.messages.size
    assert_equal "Reservación actualizada", page.messages.first.subject
    assert_equal "Hola, Lucía", page.messages.first.body.strip
    assert_equal Time.zone.at(1798000000.321r), page.messages.first.received_at
    last_page = mailbox.page(since: since, page_token: page.next_page_token)
    assert_empty last_page.messages
    assert_nil last_page.next_page_token
    assert_equal [ "/gmail/v1/users/me/messages", "/gmail/v1/users/me/messages/abc", "/gmail/v1/users/me/messages" ], http.requests.map { |uri, _| uri.path }
    list, get, following = http.requests.map do |uri, headers|
      assert_equal "Bearer access", headers.fetch("Authorization")
      URI.decode_www_form(uri.query).to_h
    end
    assert_equal "30", list["maxResults"]
    assert_equal "false", list["includeSpamTrash"]
    assert_includes list["q"], "from:automated@airbnb.com"
    assert_includes list["q"], "after:#{since.to_i}"
    assert_includes list["q"], 'subject:"Reservación confirmada"'
    assert_includes list["q"], 'subject:"Reservación actualizada"'
    assert_includes list["q"], 'subject:"Cancelada"'
    assert_equal "raw", get["format"]
    assert_equal list.merge("pageToken" => "next+"), following
  end

  test "decodes multipart plain text but never accepts HTML or attachments as the body" do
    multipart = gmail_message(type: 'multipart/alternative; boundary="b"', body: <<~MAIL)
      --b
      Content-Type: text/plain; charset=UTF-8
      Content-Transfer-Encoding: quoted-printable

      Hola, Luc=C3=ADa
      --b
      Content-Type: text/html

      <p>Hola</p>
      --b--
    MAIL
    messages = read_messages(multipart, gmail_message(type: "text/html"), gmail_message(extra: "Content-Disposition: attachment; filename=test.txt"))
    assert_equal [ "Hola, Lucía", "", "" ], messages.map { |m| m.body.strip }
  end

  test "rejects forged or ambiguous senders and trusts only the top Gmail verdict" do
    rejected = [
      gmail_message(auth: nil),
      gmail_message(from: "automated@airbnb.com\0"),
      gmail_message(from: "Airbnb <automated@airbnb.com.other.test>"),
      gmail_message(from: "automated@airbnb.com, otro@example.org"),
      gmail_message(extra: "From: otro@example.org"),
      gmail_message(extra: "Subject: Otro asunto"),
      gmail_message(auth: "other.test; dkim=pass header.i=@airbnb.com"),
      gmail_message(auth: "mx.google.com; dkim=pass header.i=@airbnb.com.test"),
      gmail_message(auth: "mx.google.com; dkim=pass header.i=@fakeairbnb.com"),
      gmail_message(auth: "mx.google.com; dkim=pass header.i=@sendgrid.info; dkim=fail header.i=@airbnb.com"),
      gmail_message(auth: "mx.google.com; dkim=fail header.i=@airbnb.com\r\nAuthentication-Results: #{AUTH}"),
      gmail_message(auth: "mx.google.com; spf=pass smtp.mailfrom=airbnb.com"),
      gmail_message.merge(labelIds: [ "SPAM" ]),
      gmail_message.merge(labelIds: [ "TRASH" ])
    ]
    assert_empty read_messages(*rejected)
  end

  test "never propagates identifiers, server responses, or underlying exception details" do
    [ RuntimeError.new("private message"), Gmail::Response.new("401", "private response"),
      { messages: [ { id: "../private" } ] } ].each do |response|
      error = assert_raises(AirbnbMailbox::Error) do
        AirbnbMailbox.new("access", http: Gmail.new(response)).page(since: Time.current)
      end
      assert_nil error.cause
      assert_no_match(/access|private/, error.message)
    end
  end

  test "rate limits and temporary failures can be retried without exposing Google's response" do
    responses = [
      Gmail::Response.new("429", "private"),
      Gmail::Response.new("403", '{"error":{"errors":[{"reason":"userRateLimitExceeded"}]}}'),
      Gmail::Response.new("503", "private"),
      Net::ReadTimeout.new("private")
    ]
    responses.each do |response|
      error = assert_raises(AirbnbMailbox::TemporaryError) do
        AirbnbMailbox.new("access", http: Gmail.new(response)).page(since: Time.current)
      end
      assert_nil error.cause
      refute_match(/private|access|userRateLimitExceeded/, error.message)
    end

    denied = Gmail::Response.new("403", '{"error":{"errors":[{"reason":"forbidden"}]}}')
    error = assert_raises(AirbnbMailbox::Error) do
      AirbnbMailbox.new("access", http: Gmail.new(denied)).page(since: Time.current)
    end
    assert_instance_of AirbnbMailbox::Error, error
  end

  test "finance alone reads authenticated legacy HTML payouts without a lower date bound" do
    data = gmail_message(from: "Airbnb <express@airbnb.com>", type: 'multipart/alternative; boundary="old"', body: <<~MAIL)
      --old
      Content-Type: text/plain; charset=UTF-8

      Payment notification
      --old
      Content-Type: text/html; charset=UTF-8

      <table><tr><th>Details</th><th>Amount</th></tr>
      <tr><td>Reservation</td><td>05/28/2024 - 05/30/2024</td><td>HM12345678 - Guest - Home</td>
      <td>Listing ID: 123</td><td>$58.20</td></tr></table><p>Amount paid (USD) $58.20</p>
      --old--
    MAIL
    raw = Base64.urlsafe_decode64(data[:raw]).sub(/^Subject: .+$/, "Subject: A $58.20 payout was sent\r")
    data[:raw] = Base64.urlsafe_encode64(raw)
    assert_empty read_messages(data)
    http = Gmail.new({ messages: [ { id: "old" } ] }, data)
    api = AirbnbMailbox.new("access", http: http)
    item = api.page(since: nil, income_before: Time.current).messages.sole
    query = URI.decode_www_form(http.requests.first.first.query).to_h.fetch("q")
    assert_includes query, "from:express@airbnb.com"
    refute_includes query, "after:"
    assert_includes query, "before:"
    assert_equal "old", item.id
    kind, details = AirbnbIncomeParser.new(item.message).parse
    assert_equal "payout", kind
    assert_equal 5820, details[:total]
    assert_equal Date.new(2024, 5, 28), details[:lines].sole[:starts_on]
  end

  private
    def gmail_message(from: "Airbnb <automated@airbnb.com>", auth: AUTH, extra: nil, type: "text/plain; charset=UTF-8", body: "Hola, Lucía")
      raw = [ auth && "Authentication-Results: #{auth}", extra, "From: #{from}",
        "Subject: =?UTF-8?Q?Reservaci=C3=B3n_actualizada?=", "Content-Type: #{type}", "", body ].compact.join("\r\n")
      { internalDate: "1798000000321", raw: Base64.urlsafe_encode64(raw, padding: false) }
    end

    def read_messages(*messages)
      list = { messages: messages.each_index.map { |i| { id: "abc#{i}" } } }
      AirbnbMailbox.new("access", http: Gmail.new(list, *messages)).page(since: Time.current).messages
    end
end
