# Brings one Google account's calendars and events into the app:
#   CalendarSync.new(account).run
#
# - The calendar list is upserted; calendars gone from Google go here too.
#   A new calendar is shown and blocks by default; only a Portuguese holiday
#   calendar starts with "all-day closes the day" on (he works from Lisbon),
#   and only calendars he can write to alert him (not holiday feeds).
# - Events sync per calendar: in full from LOOKBACK ago the first time, then
#   incrementally with Google's sync token. A 410 means the token expired:
#   start over in full. Pages are fetched first and applied in one
#   transaction, so a failed fetch never leaves a calendar half-empty.
# - Only incremental changes alert him (SyncAlerts): a full sync is the
#   whole calendar again, not news.
# - Events this app wrote carry bookingLinkId in their private extended
#   properties, which links them back to the BookingLink. When the owner
#   moves or deletes that event in Google, the link follows: new times, or
#   cancelled (and its slot is free again).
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
        calendar.notify = item["accessRole"].in?(Calendar::WRITABLE_ROLES)
      end
      calendar.update!(name: item["summaryOverride"].presence || item["summary"].presence || item["id"],
        color: item["backgroundColor"], access_role: item["accessRole"], primary: item["primary"] == true,
        default_reminders: popup_minutes(item["defaultReminders"]))
      calendar.id
    end
    account.calendars.where.not(id: seen).destroy_all
  end

  # quiet: the sync right after his own save (EventWriter) tells him nothing.
  def sync_events(calendar, retried: false, quiet: false)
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
      items.each { apply(calendar, it, alerting: !full && !quiet) }
      calendar.update!(sync_token: next_sync_token, synced_at: Time.current)
    end
  rescue GoogleCalendar::GoneError
    raise if retried
    calendar.update!(sync_token: nil)
    sync_events(calendar, retried: true, quiet:)
  end

  # One event Google just returned to a write of ours (EventWriter): mirrored
  # now, never alerting (he did it).
  def absorb(calendar, item) = apply(calendar, item)

  private

  def client = @client ||= account.client
  def zone = account.user.zone
  def alerts = @alerts ||= SyncAlerts.new(account.user)

  def apply(calendar, item, alerting: false)
    existing = calendar.events.find_by(google_id: item["id"])

    if item["status"] == "cancelled"
      follow_cancelled_booking(calendar, item["id"])
      alerts.cancelled(existing) if alerting && existing
      return existing&.delete
    end

    starts_at, ends_at, all_day = times(item)
    return unless starts_at && ends_at
    follow_moved_booking(calendar, item["id"], starts_at, ends_at)

    before = existing&.attributes&.slice("starts_at", "ends_at", "attendees", "response_status")
    event = existing || calendar.events.new(google_id: item["id"])
    event.update!(details(item).merge(starts_at:, ends_at:, all_day:))
    alerts.changed(event, before) if alerting
  end

  # Google's "self" means the owner of the calendar this copy sits on, which
  # for a calendar someone shared with him is them. So he is only ever
  # recognised by his own accounts' addresses.
  def details(item)
    me = Array(item["attendees"]).find { it["email"].to_s.downcase.in?(my_emails) }
    {
      title: item["summary"], status: item["status"] || "confirmed",
      # An invitation he declined doesn't take his time, like a "Free" one.
      transparent: item["transparency"] == "transparent" || me&.dig("responseStatus") == "declined",
      html_link: item["htmlLink"], meet_url: item["hangoutLink"],
      booking_link_id: booking_link_id(item),
      description: item["description"]&.truncate(10_000), location: item["location"]&.truncate(255),
      organizer_email: item.dig("organizer", "email"), organizer_name: item.dig("organizer", "displayName"),
      creator_email: item.dig("creator", "email"),
      mine: mine?(item),
      response_status: (me["responseStatus"] if me && !mine?(item)),
      attendees: Array(item["attendees"]).map { it.slice("email", "displayName", "responseStatus", "self", "organizer") },
      reminders: (popup_minutes(item.dig("reminders", "overrides")) if item.dig("reminders", "useDefault") == false),
      recurring_event_id: item["recurringEventId"]
    }
  end

  # He made it or organises it, from any of his accounts. Otherwise someone
  # else did: an invitation, or an event someone added to a shared calendar.
  def mine?(item)
    emails = [ item.dig("organizer", "email"), item.dig("creator", "email") ].compact.map(&:downcase)
    emails.empty? || emails.intersect?(my_emails)
  end

  def my_emails = @my_emails ||= account.user.google_accounts.pluck(:email).map(&:downcase)

  def popup_minutes(reminders)
    Array(reminders).select { it["method"] == "popup" }.map { it["minutes"].to_i }.uniq.sort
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

  # Only the link's own copy counts: the same event can also arrive through a
  # calendar shared into another of his accounts.
  def booked_link(calendar, google_id)
    account.user.booking_links.booked.find_by(calendar:, google_event_id: google_id)
  end

  # Gone from the link's calendar: deleted, or moved to another of his
  # calendars (Google keeps the id when an event changes calendar, and the
  # old calendar reports it cancelled). Moved, the link follows it there.
  # When a calendar can't be asked (another account's access lapsed, Google
  # hiccups), the link stays as it is: better a booked call left in place
  # than one cancelled by mistake, and this account's sync carries on.
  def follow_cancelled_booking(calendar, google_id)
    link = booked_link(calendar, google_id) or return
    case (moved_to = calendar_now_holding(google_id, except: calendar))
    when Calendar then link.update!(calendar: moved_to)
    when :unknown then Rails.logger.warn("[sync] link #{link.id}: couldn't tell whether its call moved; left as it is")
    else link.update!(status: "cancelled", cancelled_at: Time.current)
    end
  end

  # The other calendar of his now holding the event, nil if none does,
  # :unknown if one couldn't be asked.
  def calendar_now_holding(google_id, except:)
    unknown = false
    found = account.user.calendars.writable.where.not(id: except.id).includes(:google_account).find do |other|
      next false unless other.google_account.connected?
      other.google_account.client.get_event(other.google_id, google_id)["status"] != "cancelled"
    rescue GoogleCalendar::Error, Faraday::Error => error
      unknown = true unless error.respond_to?(:status) && error.status.in?([ 404, 410 ])
      false
    end
    found || (unknown ? :unknown : nil)
  end

  def follow_moved_booking(calendar, google_id, starts_at, ends_at)
    link = booked_link(calendar, google_id) or return
    link.update!(starts_at:, ends_at:) if link.starts_at != starts_at || link.ends_at != ends_at
  end

  def booking_link_id(item)
    id = item.dig("extendedProperties", "private", "bookingLinkId")
    id if id && BookingLink.exists?(id:)
  end
end
