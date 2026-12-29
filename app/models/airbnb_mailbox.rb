require "base64"
require "mail"
require "net/http"

class AirbnbMailbox
  class Error < StandardError; end
  class TemporaryError < Error; end

  Page = Data.define(:messages, :next_page_token)
  Message = Data.define(:subject, :body, :received_at)
  SENDER = "automated@airbnb.com"
  QUERY = %(from:#{SENDER} {subject:"Reservación confirmada" subject:"Reservación actualizada" subject:"Cancelada"})
  MESSAGES_PATH = "/gmail/v1/users/me/messages"

  def initialize(access_token, http: Net::HTTP)
    @http = http
    @headers = { "Authorization" => "Bearer #{access_token}" }
  end

  def page(since:, page_token: nil)
    @http.start("gmail.googleapis.com", 443, use_ssl: true, open_timeout: 5, read_timeout: 15) do |connection|
      list = get(connection, MESSAGES_PATH, q: "#{QUERY} after:#{since.to_i}",
        maxResults: 30, pageToken: page_token, includeSpamTrash: false)
      messages = list.fetch("messages", []).filter_map do |entry|
        id = entry.fetch("id")
        raise Error unless /\A[a-zA-Z0-9_-]+\z/.match?(id)
        read_message(get(connection, "#{MESSAGES_PATH}/#{id}", format: "raw"))
      end
      Page.new(messages, list["nextPageToken"])
    end
  rescue TemporaryError
    raise
  rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, EOFError, SystemCallError
    raise TemporaryError, "No se pudo contactar con Gmail.", cause: nil
  rescue StandardError
    raise Error, "No se pudo consultar Gmail.", cause: nil
  end

  def read_message(data)
    return if Array(data["labelIds"]).intersect?(%w[ SPAM TRASH ])
    mail = Mail.read_from_string(Base64.urlsafe_decode64(data.fetch("raw")))
    return unless authenticated?(mail)

    received_at = Time.zone.at(Integer(data.fetch("internalDate")) / 1000r)
    Message.new(mail.subject.to_s, plain_text(mail), received_at)
  end

  private
    def get(connection, path, **query)
      response = connection.get("#{path}?#{URI.encode_www_form(query.compact)}", @headers)
      if temporarily_unavailable?(response)
        raise TemporaryError, "Gmail no está disponible temporalmente.", cause: nil
      end
      raise Error unless response.code == "200"
      JSON.parse(response.body)
    end

    def temporarily_unavailable?(response)
      return true if response.code == "429" || response.code.start_with?("5")
      return false unless response.code == "403"

      errors = JSON.parse(response.body).dig("error", "errors")
      Array(errors).any? { |error| %w[ rateLimitExceeded userRateLimitExceeded ].include?(error["reason"]) }
    end

    def authenticated?(mail)
      headers = mail.header.raw_source
      return false if headers.include?("\0")
      return false unless headers.scan(/^From[ \t]*:/i).one? && headers.scan(/^Subject[ \t]*:/i).size <= 1
      return false unless mail.from == [ SENDER ]

      server, *results = Array(mail["Authentication-Results"]).first&.value.to_s.split(";")
      return false unless server&.strip == "mx.google.com"

      results.any? do |result|
        result.match?(/\A\s*dkim=pass\s/i) &&
          result.match?(/\sheader\.(?:i=@|d=)(?:[a-z0-9-]+\.)*airbnb\.com(?:\s|\z)/i)
      end
    end

    def plain_text(mail)
      part = mail.multipart? ? mail.text_part : mail
      return "" unless part && !part.attachment? && [ nil, "text/plain" ].include?(part.mime_type)

      part.decoded.encode("UTF-8").scrub
    rescue EncodingError, ArgumentError
      ""
    end
end
