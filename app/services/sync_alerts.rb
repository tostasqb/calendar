# Decides which synced changes are worth telling him about (CalendarSync
# calls it for incremental changes only), and words them.
#
#   changed(event, before)  # after an event was created (before = nil) or updated
#   cancelled(event)        # before a cancelled event is removed
#
# What counts:
# - an invitation (someone else's event he's asked to answer),
# - an event someone else added to a calendar he watches,
# - someone else moving or cancelling one of theirs,
# - a reply to an event he organises,
# - a guest declining a call booked through his link,
# - a new or moved busy event on top of a booked call (from anyone).
# Only calendars that are shown and alert (Settings › Calendars), only events
# not over yet. A repeating event alerts once for the series.
class SyncAlerts
  include Rails.application.routes.url_helpers

  attr_reader :user

  def initialize(user)
    @user = user
  end

  def changed(event, before)
    return unless watched?(event)
    moved = before && (before["starts_at"] != event.starts_at || before["ends_at"] != event.ends_at)

    if event.booking_link
      guest_declined(event, before)
    elsif before.nil?
      if event.invitation?
        say "invitation", "invitation:#{series(event)}", "#{event.organizer_label} invited you: #{title(event)}", "#{when_label(event)}#{repeats(event)}", event
      elsif !event.mine
        say "added", "added:#{series(event)}", "New on #{event.calendar.name}: #{title(event)}", "#{when_label(event)}#{repeats(event)}", event
      end
    elsif !event.mine && moved
      # A moved series changes every instance at once: one alert a day for it.
      key = event.recurring_event_id ? "moved:#{event.recurring_event_id}:#{Date.current}" : "moved:#{event.google_id}:#{event.starts_at.to_i}"
      say "moved", key, "Moved: #{title(event)}", "Now #{when_label(event)}#{repeats(event)}", event
    elsif event.mine
      replies(event, before)
    end

    conflicts(event) if before.nil? || moved
  end

  def cancelled(event)
    return unless watched?(event) && !event.mine && !event.booking_link_id
    say "cancelled", "cancelled:#{series(event)}", "Cancelled: #{title(event)}", "Was #{when_label(event)}", event
  end

  private

  def watched?(event) = event.calendar.shown && event.calendar.notify && event.ends_at > Time.current

  def replies(event, before)
    was = Array(before&.dig("attendees")).to_h { [ it["email"], it["responseStatus"] ] }
    event.attendees.each do |person|
      next if person["organizer"] || mine?(person["email"])
      status = person["responseStatus"]
      next unless status.in?(%w[accepted declined tentative]) && was[person["email"]] != status
      name = person["displayName"].presence || person["email"]
      say "reply", "reply:#{series(event)}:#{person["email"]}:#{status}", "#{name} #{REPLIES.fetch(status)}: #{title(event)}", when_label(event), event
    end
  end

  REPLIES = { "accepted" => "accepted", "declined" => "declined", "tentative" => "said maybe" }.freeze

  def guest_declined(event, before)
    link = event.booking_link
    guest = event.attendees.find { it["email"].to_s.casecmp?(link.guest_email.to_s) }
    return unless guest && guest["responseStatus"] == "declined"
    return if Array(before&.dig("attendees")).any? { it["email"] == guest["email"] && it["responseStatus"] == "declined" }
    say "guest_declined", "guest_declined:#{link.id}:#{event.starts_at.to_i}", "#{link.guest_name.presence || guest["email"]} declined: #{link.title}",
      when_label(event), event
  end

  # Something that takes his time now sits on a call a guest booked.
  def conflicts(event)
    return unless event.blocks? && !event.all_day
    user.booking_links.booked.where("starts_at < ? AND ends_at > ?", event.ends_at, event.starts_at)
      .where("google_event_id IS DISTINCT FROM ?", event.google_id).find_each do |link|
      say "conflict", "conflict:#{event.google_id}:#{link.id}:#{event.starts_at.to_i}",
        "Clash: #{title(event)} is on top of your call with #{link.guest_name.presence || "your guest"}",
        "#{link.title}, #{when_label(link)}", event
    end
  end

  def say(kind, key, title, body, event)
    Alert.notify(user, kind, key:, title:, body:, url: event_path(event.google_id))
  end

  def mine?(email) = email.to_s.downcase.in?(my_emails)
  def my_emails = @my_emails ||= user.google_accounts.pluck(:email).map(&:downcase)

  def series(event) = event.recurring_event_id || event.google_id
  def repeats(event) = event.recurring_event_id ? " · repeats" : ""
  def title(event) = event.title.presence || "(no title)"

  def when_label(item)
    starts = item.starts_at.in_time_zone(user.zone)
    return starts.strftime("%a %-d %b, all day") if item.respond_to?(:all_day) && item.all_day
    "#{starts.strftime("%a %-d %b, %H:%M")}–#{item.ends_at.in_time_zone(user.zone).strftime("%H:%M")}"
  end
end
