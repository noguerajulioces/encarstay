class AirbnbReservation < ApplicationRecord
  scope :identified, -> { where(cancelled_at: nil).where.not(first_name: nil) }

  def host_url
    self.class.host_url(code)
  end

  def self.host_url(code)
    "https://www.airbnb.com/hosting/reservations/details/#{code}" if code.to_s.match?(/\A#{AirbnbNotice::CODE}\z/)
  end

  # Gmail can return newer pages before the original confirmation.
  def self.receive(notice, at:)
    record = find_or_initialize_by(code: notice.code)
    return if record.cancelled_at

    case notice.kind
    when :confirmed
      return if record.confirmed_at && record.confirmed_at >= at
      record.assign_attributes(notice.to_h.except(:kind))
      record.confirmed_at = at
    when :updated
      record.changed_at = [ record.changed_at, at ].compact.max
    when :cancelled
      record.assign_attributes(cancelled_at: at, first_name: nil)
    end
    record.save! if record.changed?
  end

  def self.prune!
    where(changed_at: nil, ends_on: ...(Date.current - 2)).or(where(created_at: ...2.years.ago)).delete_all
  end

  def self.for_event(event)
    source = event.calendar_source
    listing = source.airbnb_id
    return unless listing && source.current_for_display? && GmailConnection.fresh?
    return unless CalendarSource.active.includes(:property).count { |s| s.airbnb_id == listing } == 1

    candidates = identified.where(listing_id: listing)
    if (code = event.airbnb_code)
      record = candidates.find_by(code: code)
      return unless record
      return record if record.changed_at && record.changed_at <= source.last_synced_at
      return record if !record.changed_at && record.starts_on == event.starts_on && record.ends_on == event.ends_on
    elsif !source.tokenized_airbnb? && event.summary.to_s.strip.casecmp?("Reserved") && !event.reservation_link?
      by_dates = candidates.where(starts_on: event.starts_on, ends_on: event.ends_on).limit(2).to_a
      record = by_dates.first
      return record if by_dates.one? && !record.changed_at && record.confirmed_at && record.confirmed_at <= source.last_synced_at
    end
    nil
  end
end
