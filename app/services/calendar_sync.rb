# Brings one Google account's calendars and events into the app:
#   CalendarSync.new(account).run
#
# - The calendar list is upserted; calendars gone from Google go here too.
#   A new calendar is shown and blocks by default; only a Portuguese holiday
#   calendar starts with "all-day closes the day" on (he works from Lisbon).
# - Events sync per calendar: in full from LOOKBACK ago the first time, then
#   incrementally with Google's sync token. A 410 means the token expired:
#   start over in full. Pages are fetched first and applied in one
#   transaction, so a failed fetch never leaves a calendar half-empty.
# - Events this app wrote carry bookingLinkId in their private extended
#   properties, which links them back to the BookingLink.
class CalendarSync
  LOOKBACK = 30.days

  attr_reader :account

  def initialize(account)
    @account = account
  end

  def run
    return unless account.connected?
    sync_calendar_list
    account.calendars.each { sync_events(it) }
    account.update!(synced_at: Time.current, sync_error: nil)
  rescue GoogleCalendar::AuthError
    account.update!(sync_error: "Google refused this account's access. Connect it again.")
  rescue GoogleCalendar::Error, Faraday::Error => error
    account.update!(sync_error: error.message.truncate(200))
  end

  def sync_calendar_list
    seen = client.calendar_list.map do |item|
      calendar = account.calendars.find_or_initialize_by(google_id: item["id"])
      if calendar.new_record?
        calendar.shown = !item["hidden"]
        calendar.all_day_blocks = item["id"].include?("#holiday@") && item["id"].match?(/portugu/i)
      end
      calendar.update!(name: item["summaryOverride"].presence || item["summary"].presence || item["id"],
        color: item["backgroundColor"], access_role: item["accessRole"], primary: item["primary"] == true)
      calendar.id
    end
    account.calendars.where.not(id: seen).destroy_all
  end

  def sync_events(calendar, retried: false)
    full = calendar.sync_token.blank?
    items = []
    page_token = nil
    next_sync_token = nil
    loop do
      page = client.events(calendar.google_id, sync_token: calendar.sync_token, time_min: (LOOKBACK.ago if full), page_token:)
      items.concat(page.fetch("items", []))
      next_sync_token = page["nextSyncToken"]
      page_token = page["nextPageToken"] or break
    end

    Event.transaction do
      calendar.events.delete_all if full
      items.each { apply(calendar, it) }
      calendar.update!(sync_token: next_sync_token, synced_at: Time.current)
    end
  rescue GoogleCalendar::GoneError
    raise if retried
    calendar.update!(sync_token: nil)
    sync_events(calendar, retried: true)
  end

  private

  def client = @client ||= account.client
  def zone = account.user.zone

  def apply(calendar, item)
    return calendar.events.where(google_id: item["id"]).delete_all if item["status"] == "cancelled"

    starts_at, ends_at, all_day = times(item)
    return unless starts_at && ends_at

    calendar.events.find_or_initialize_by(google_id: item["id"]).update!(
      title: item["summary"], status: item["status"] || "confirmed",
      starts_at:, ends_at:, all_day:,
      # An invitation he declined doesn't take his time, like a "Free" one.
      transparent: item["transparency"] == "transparent" || declined?(item),
      html_link: item["htmlLink"], meet_url: item["hangoutLink"],
      booking_link_id: booking_link_id(item)
    )
  end

  # All-day events give dates (the end is exclusive); they become whole days
  # in the owner's zone.
  def times(item)
    if (date = item.dig("start", "date"))
      [ zone.parse(date), zone.parse(item.dig("end", "date")), true ]
    elsif (time = item.dig("start", "dateTime"))
      [ Time.iso8601(time), Time.iso8601(item.dig("end", "dateTime")), false ]
    end
  end

  def declined?(item)
    Array(item["attendees"]).any? { it["self"] && it["responseStatus"] == "declined" }
  end

  def booking_link_id(item)
    id = item.dig("extendedProperties", "private", "bookingLinkId")
    id if id && BookingLink.exists?(id:)
  end
end
