# A mirror of one Google event (an instance, for recurring ones: synced with
# singleEvents=true). All-day events span whole days in the owner's zone.
class Event < ApplicationRecord
  belongs_to :calendar
  belongs_to :booking_link, optional: true

  scope :live, -> { where.not(status: "cancelled") }
  scope :overlapping, ->(from, to) { where("events.starts_at < ? AND events.ends_at > ?", to, from) }

  # Minutes before the start to remind him: the event's own, else its
  # calendar's defaults (Google's "useDefault"). Those defaults are for timed
  # events: an all-day event only reminds with reminders of its own.
  def reminder_minutes = (reminders || (all_day ? [] : calendar.default_reminders)).map(&:to_i).uniq

  def invitation? = !mine && response_status.present?
  def declined? = response_status == "declined"
  def organizer_label = organizer_name.presence || organizer_email

  # What Google lets him change from here: an event in a calendar he can
  # write to that belongs to that calendar, whether he made it or someone
  # sharing the calendar did (in Google Calendar, say). An invitation's copy
  # is the organiser's to change (he answers it), and a booked call moves or
  # cancels through its link.
  def editable?
    return false unless calendar.writable? && !booking_link_id
    mine || organizer_email.to_s.casecmp?(calendar.google_id)
  end

  # The rule the owner should be able to state: timed events block unless
  # marked "Free"; all-day ones exactly when their calendar says so (Google
  # marks every holiday "Free", and "All-day closes the day" on a holiday
  # calendar is him saying it closes anyway); hidden-from-booking calendars
  # never do.
  def blocks?
    return false if status == "cancelled" || declined? || !calendar.blocks
    all_day ? calendar.all_day_blocks : !transparent
  end
end
