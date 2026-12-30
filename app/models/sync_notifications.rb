class SyncNotifications
  Item = Data.define(:kind, :issue, :synced_at, :property, :key, :read)

  attr_reader :items, :connected, :mail_status, :pending_calendar

  def initialize(user, properties: Property.active.alphabetically.includes(:calendar_sources))
    @read_keys = user.read_sync_notifications.to_set
    calendars = properties.flat_map(&:calendar_sources).select(&:active?)
    gmail = GmailConnection.select(:id, :synced_at, :failed_at, :started_at, :income_synced_at, :income_failed_at).first
    @connected = gmail.present? || calendars.any?
    @mail_status = gmail&.sync_status || :disconnected
    waiting, monitored = calendars.partition(&:awaiting_first_sync?)
    @pending_calendar = waiting.any?

    @items = monitored.filter_map do |source|
      next if source.current_for_display?
      issue = source.last_status.present? && source.last_status != "ok" ? :failed : :stale
      item(:calendar, source, issue, source.last_synced_at)
    end
    return unless gmail

    @items << item(:gmail, gmail, mail_status, gmail.synced_at) if mail_status.in?(%i[ failed stale ])
    @items << item(:income, gmail, :failed, gmail.income_synced_at) if gmail.income_failed_at
  end

  def self.mark(user, keys, read:)
    user.with_lock do
      active = new(user).items.map(&:key)
      selected = active & keys
      next if selected.empty?

      kept = user.read_sync_notifications & active
      updated = read ? kept | selected : kept - selected
      user.update_column(:read_sync_notifications, updated) unless updated == user.read_sync_notifications
    end
  end

  private
    def item(kind, source, issue, synced_at)
      identity = [ kind, source.id, issue, synced_at&.utc&.iso8601(6) ]
      if kind == :calendar
        identity << source.ical_url
        property = source.property
      end
      key = Digest::SHA256.hexdigest(identity.join("/"))
      Item.new(kind, issue, synced_at, property, key, @read_keys.include?(key))
    end
end
