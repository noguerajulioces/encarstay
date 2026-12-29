# Keep Gmail financial data separate from the guest directory and the TV cache.
class AirbnbIncomeImport
  def initialize(connection)
    @link = connection
  end

  def advance(mailbox: nil)
    position = cursor
    cutoff = @link.income_started_at || Time.current.change(usec: 0)
    mailbox ||= AirbnbMailbox.new(GmailAuthorization.new.access_token(@link.refresh_token))
    page = mailbox.page(since: @link.income_synced_at&.-(10.minutes),
      income_before: cutoff, page_token: @link.income_page_token)

    @link.with_lock do
      return false unless cursor == position
      page.messages.each do |item|
        event = AirbnbIncomeEvent.find_or_initialize_by(message_id: item.id)
        kind, details = parse_message(item.message)
        event.update!(gmail_connection: @link, received_at: item.message.received_at, kind:, details:)
      end
      @link.income_failed_at = nil
      @link.income_page_token = page.next_page_token
      @link.income_started_at = page.next_page_token ? cutoff : nil
      @link.income_synced_at = cutoff unless page.next_page_token
      @link.save!
      page.next_page_token.present?
    end
  rescue AirbnbMailbox::Error, GmailAuthorization::Error, ActiveSupport::MessageEncryptor::InvalidMessage => error
    state = { income_failed_at: Time.current }
    state.merge!(income_started_at: nil, income_page_token: nil) unless error.is_a?(AirbnbMailbox::TemporaryError)
    GmailConnection.where(id: @link.id).where(position).update_all(state)
    raise
  end

  def retry_unrecognized!
    mailbox = AirbnbMailbox.new(GmailAuthorization.new.access_token(@link.refresh_token))
    AirbnbIncomeEvent.where(gmail_connection: @link, kind: %w[ unknown unmatched ]).find_each do |event|
      message = mailbox.income_message(event.message_id)
      next unless message
      kind, details = parse_message(message)
      event.update!(kind:, details:) unless %w[ unknown unmatched ].include?(kind)
    end
  end

  private
    def parse_message(message)
      parser = AirbnbIncomeParser.new(message)
      kind, details = parser.parse
      AirbnbGuestName.remember(details[:code], parser.guest_name, at: message.received_at) if kind == "confirmed"
      [ kind, details ]
    end

    def cursor
      @link.slice(:income_started_at, :income_page_token, :income_synced_at)
    end
end
