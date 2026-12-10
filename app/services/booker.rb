# Puts a guest's chosen time into the owner's calendar, moves it, or cancels it.
#
#   Booker.new(link).book(starts_at:, name:, email:, message:, time_zone:, others:)
#   Booker.new(link).reschedule(starts_at:)
#   Booker.new(link).cancel
#
# A time is only taken if Availability still offers it *and* Google's own
# freeBusy agrees right now: the local mirror can be a few minutes behind
# (the sync runs every 5), and a guest must never land on top of something
# the owner added a minute ago. Bookings are serialized with a lock on his row.
#
# The event goes into the link's calendar (else User#booking_calendar) with
# the guest (and whoever they invited along) as attendees and, by default, a
# Google Meet; Google sends the invites, and the updates when it moves or is
# cancelled. A demo account (no Google tokens, db/seeds.rb) books locally only.
class Booker
  class Taken < StandardError; end
  class Failed < StandardError; end

  attr_reader :link

  def initialize(link)
    @link = link
  end

  def book(starts_at:, name:, email:, message: nil, time_zone: nil, others: [])
    user.with_lock do
      ensure_free!(starts_at)
      ends_at = starts_at + link.duration
      link.assign_attributes(guest_name: name, guest_email: email, guest_message: message.presence, guest_time_zone: time_zone, other_guests: others)
      remote = google { client&.insert_event(calendar.google_id, event_body(starts_at, ends_at)) }
      link.update!(status: "booked", starts_at:, ends_at:, booked_at: Time.current, calendar:,
        google_event_id: remote&.dig("id"), meet_url: remote&.dig("hangoutLink"))
      mirror(remote)
    end
  end

  def reschedule(starts_at:)
    user.with_lock do
      ensure_free!(starts_at, moving: true)
      ends_at = starts_at + link.duration
      google { client&.patch_event(calendar.google_id, link.google_event_id, times_body(starts_at, ends_at)) if link.google_event_id }
      link.update!(starts_at:, ends_at:)
      link.events.update_all(starts_at:, ends_at:)
    end
  end

  def cancel
    google { client&.delete_event(calendar.google_id, link.google_event_id) } if link.calendar && link.google_event_id
    link.events.delete_all
    link.update!(status: "cancelled", cancelled_at: Time.current)
  end

  private

  def user = link.user
  def calendar = @calendar ||= (link.booked? ? link.calendar : link.target_calendar) || raise(Failed, "no calendar to write to")
  def account = calendar.google_account
  def client = account.connected? ? account.client : nil

  def ensure_free!(starts_at, moving: false)
    date = starts_at.in_time_zone(user.zone).to_date
    raise Taken unless date.in?(link.days)
    offered = Availability.new(user, date, ignoring: (link if moving)).slots_for(link.duration_minutes)
    raise Taken unless offered.include?(starts_at)
    raise Taken if busy_at_google?(starts_at, starts_at + link.duration, moving:)
  end

  # Whole-day busy blocks are left out: Google reports all-day events marked
  # Busy, but whether those close a day is the owner's per-calendar choice, which
  # Availability already applied. So is the booking's own event when moving.
  def busy_at_google?(starts_at, ends_at, moving:)
    buffer = user.buffer_minutes.minutes
    user.google_accounts.select(&:connected?).any? do |account|
      ids = account.calendars.blocking.pluck(:google_id)
      next false if ids.empty?
      google { account.client.busy(ids, starts_at - buffer, ends_at + buffer) }.any? do |busy|
        next false if whole_days?(busy)
        next false if moving && busy.begin == link.starts_at && busy.end == link.ends_at
        true
      end
    end
  end

  def whole_days?(range)
    from = range.begin.in_time_zone(user.zone)
    from == from.beginning_of_day && ((range.end - range.begin) % 1.day).zero?
  end

  def google
    yield
  rescue GoogleCalendar::Error, Faraday::Error => error
    Rails.logger.error("[booker] link #{link.id}: #{error.class}: #{error.message}")
    raise Failed, error.message
  end

  def event_body(starts_at, ends_at)
    body = times_body(starts_at, ends_at).merge(
      summary: "#{link.title} · #{link.guest_name}",
      description: description,
      attendees: [ { email: link.guest_email, displayName: link.guest_name },
        *link.other_guests.map { { email: it["email"], displayName: it["name"].presence }.compact } ],
      extendedProperties: { private: { bookingLinkId: link.id.to_s } }
    )
    body[:conferenceData] = { createRequest: { requestId: SecureRandom.uuid, conferenceSolutionKey: { type: "hangoutsMeet" } } } if link.meet
    body
  end

  def times_body(starts_at, ends_at)
    tz = user.zone.tzinfo.name
    { start: { dateTime: starts_at.iso8601, timeZone: tz }, end: { dateTime: ends_at.iso8601, timeZone: tz } }
  end

  # Every attendee reads this. With only the guest, it carries their message
  # and their link back. Once they invite others, neither: the message was
  # written to him (he has it on the link's page and in the alert), and the
  # link moves or cancels the call, which is the guest's alone.
  def description
    alone = link.other_guests.empty?
    [ link.notes.presence,
      ("#{link.guest_name}: #{link.guest_message}" if alone && link.guest_message.present?),
      ("Booked through #{Rails.application.routes.url_helpers.guest_booking_url(link)}" if alone) ].compact.join("\n\n")
  end

  # The week shows the booking at once, before the next sync brings it back.
  def mirror(remote)
    calendar.events.find_or_initialize_by(google_id: remote&.dig("id") || "local-#{link.id}").update!(
      title: "#{link.title} · #{link.guest_name}", starts_at: link.starts_at, ends_at: link.ends_at,
      booking_link: link, html_link: remote&.dig("htmlLink"), meet_url: link.meet_url
    )
  end
end
