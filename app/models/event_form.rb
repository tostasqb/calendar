# The "+ Event" form and its edit (design: + New · Event): what, when, how
# long, which calendar, guests, Meet, place, notes, reminder. Turns into the
# body Google's events.insert / patch take.
#
# An edit sends only what the form can say without losing anything: the time
# only when it changed (so an event set in another time zone keeps it), the
# reminders only when he picked others, guests already there with their
# answers, and a multi-day all-day event keeps its days.
class EventForm
  include ActiveModel::Model
  include ActiveModel::Attributes

  LENGTHS = [ 15, 30, 45, 60, 90 ].freeze
  REMINDERS = { "Calendar default" => "default", "None" => "none", "5 min before" => "5", "10 min before" => "10",
                "30 min before" => "30", "1 hour before" => "60", "1 day before" => "1440" }.freeze
  KEEP = "keep" # reminders as set in Google (more than one, or a time not listed)

  attribute :title, :string
  attribute :calendar_id, :integer
  attribute :date, :date
  attribute :start, :string
  attribute :minutes, :integer, default: 30
  attribute :all_day, :boolean, default: false
  attribute :days, :integer, default: 1
  attribute :guests, :string
  attribute :meet, :boolean, default: false
  attribute :location, :string
  attribute :description, :string
  attribute :reminder, :string, default: "default"
  attribute :client_id, :string # Google event id chosen up front: a resubmit can't duplicate

  attr_accessor :user, :event

  validates :title, presence: true, length: { maximum: 200 }
  validates :date, presence: true
  validates :start, format: { with: /\A([01]\d|2[0-3]):[0-5]\d\z/ }, unless: :all_day
  validates :minutes, numericality: { only_integer: true, in: 5..(14 * 24 * 60) }, unless: :all_day
  validates :days, numericality: { only_integer: true, in: 1..366 }
  validates :reminder, inclusion: { in: REMINDERS.values + [ KEEP ] }
  validates :client_id, format: { with: /\A[a-v0-9]{26}\z/ }, unless: :persisted?
  validate :calendar_is_writable
  validate :guests_are_emails

  # Google's ids: base32hex (a–v, 0–9).
  def self.new_client_id = SecureRandom.random_bytes(16).unpack1("B*").scan(/.{1,5}/).first(26).map { it.ljust(5, "0").to_i(2).to_s(32) }.join

  def self.from(event, user)
    zone = user.zone
    starts = event.starts_at.in_time_zone(zone)
    new(user:, event:, title: event.title, calendar_id: event.calendar_id, date: starts.to_date, start: starts.strftime("%H:%M"),
      minutes: ((event.ends_at - event.starts_at) / 60).round, all_day: event.all_day,
      days: event.all_day ? [ (event.ends_at.in_time_zone(zone).to_date - starts.to_date).to_i, 1 ].max : 1,
      guests: event.attendees.reject { it["organizer"] || user_emails(user).include?(it["email"].to_s.downcase) }.map { it["email"] }.join(", "),
      meet: event.meet_url.present?, location: event.location, description: event.description, reminder: reminder_of(event))
  end

  def self.reminder_of(event)
    return "default" if event.reminders.nil?
    return "none" if event.reminders.empty?
    value = event.reminders.first.to_s
    event.reminders.size == 1 && REMINDERS.value?(value) ? value : KEEP
  end

  def self.user_emails(user) = user.google_accounts.pluck(:email).map(&:downcase)

  def calendar = user.calendars.writable.find_by(id: calendar_id)
  def guest_emails = guests.to_s.split(/[\s,;]+/).map(&:strip).reject(&:blank?).map(&:downcase).uniq
  def persisted? = event.present?

  def starts_at = all_day ? user.day_start(date) : user.zone.local(date.year, date.month, date.day, *start.to_s.split(":").map(&:to_i))
  def ends_at = all_day ? user.day_start(date + days) : starts_at + minutes.minutes

  def reminder_options
    options = REMINDERS.dup
    options["As set in Google"] = KEEP if reminder == KEEP
    options
  end

  def to_google
    body = { summary: title, location: location.presence, description: description.presence }
    body[:reminders] = reminders_body unless reminder == KEEP
    body.merge!(times_body) if times_changed?
    body[:attendees] = attendees_body
    if meet && event&.meet_url.blank?
      body[:conferenceData] = { createRequest: { requestId: SecureRandom.uuid, conferenceSolutionKey: { type: "hangoutsMeet" } } }
    end
    body
  end

  private

  def times_changed?
    event.nil? || event.all_day != all_day || event.starts_at != starts_at || event.ends_at != ends_at
  end

  def times_body
    return { start: { date: date.iso8601 }, end: { date: (date + days).iso8601 } } if all_day
    tz = user.zone.tzinfo.name
    { start: { dateTime: starts_at.iso8601, timeZone: tz }, end: { dateTime: ends_at.iso8601, timeZone: tz } }
  end

  def reminders_body
    case reminder
    when "default" then { useDefault: true }
    when "none" then { useDefault: false, overrides: [] }
    else { useDefault: false, overrides: [ { method: "popup", minutes: reminder.to_i } ] }
    end
  end

  # Everyone already there as Google has them (answers included) — the
  # organiser, him, and the guests still on the list — plus the new ones.
  def attendees_body
    mine = self.class.user_emails(user)
    current = event ? event.attendees.map { it.slice("email", "displayName", "responseStatus", "organizer", "optional").compact } : []
    kept = current.select { it["organizer"] || mine.include?(it["email"].to_s.downcase) || guest_emails.include?(it["email"].to_s.downcase) }
    known = kept.map { it["email"].to_s.downcase }
    kept.map { it.except("organizer") } + (guest_emails - known).map { { "email" => it } }
  end

  def calendar_is_writable
    errors.add(:calendar_id, "isn't one you can write to") unless calendar
  end

  def guests_are_emails
    bad = guest_emails.reject { it.match?(URI::MailTo::EMAIL_REGEXP) }
    errors.add(:guests, "aren't all email addresses (#{bad.join(", ")})") if bad.any?
  end
end
