class GmailConnection < ApplicationRecord
  FRESH_FOR = 20.minutes

  def self.fresh?
    where(failed_at: nil, started_at: nil).where(synced_at: FRESH_FOR.ago..).exists?
  end

  def sync_status
    return :failed if failed_at
    return :syncing if started_at || !synced_at

    synced_at >= FRESH_FOR.ago ? :fresh : :stale
  end

  def refresh_token=(value)
    self.encrypted_refresh_token = encryptor.encrypt_and_sign(value)
  end

  def refresh_token
    encryptor.decrypt_and_verify(encrypted_refresh_token)
  end

  def disconnect!
    with_lock do
      AirbnbGuestName.where(source: "gmail").delete_all
      AirbnbReservation.delete_all
      destroy!
    end
  end

  def import_page!(mailbox: nil)
    snapshot = import_position
    start = started_at || Time.current
    since = synced_at ? synced_at - 10.minutes : start - 1.year
    mailbox ||= AirbnbMailbox.new(GmailAuthorization.new.access_token(refresh_token))
    page = mailbox.page(since:, page_token:)
    with_lock do
      return false unless snapshot == import_position
      self.unrecognized = 0 unless started_at
      page.messages.each do |message|
        notice = AirbnbNotice.parse(**message.to_h)
        if notice
          AirbnbReservation.receive(notice, at: message.received_at)
          if notice.kind == :confirmed
            AirbnbGuestName.remember(notice.code, AirbnbNotice.guest_name(message.subject, notice.first_name), at: message.received_at)
          end
        else
          self.unrecognized += 1
        end
      end
      self.page_token = page.next_page_token
      self.started_at = start if page_token
      unless page_token
        self.synced_at = start
        self.started_at = nil
        self.failed_at = nil
        AirbnbReservation.prune!
      end
      save!
      page_token.present?
    end
  rescue AirbnbMailbox::Error, GmailAuthorization::Error, ActiveSupport::MessageEncryptor::InvalidMessage => error
    updates = { failed_at: Time.current }
    updates.merge!(page_token: nil, started_at: nil) unless error.is_a?(AirbnbMailbox::TemporaryError)
    self.class.where(id: id).where(snapshot).update_all(updates)
    raise
  end

  private
    def import_position
      slice(:synced_at, :started_at, :page_token)
    end

    def encryptor
      key = Rails.application.key_generator.generate_key("gmail-airbnb-v1", 32)
      ActiveSupport::MessageEncryptor.new(key, cipher: "aes-256-gcm", serializer: :json)
    end
end
