# The owner. The app has one user; `User.owner` is that row. Everything about
# when he can be booked lives here (Availability reads it).
class User < ApplicationRecord
  # Mon–Fri, 10:00–12:30 and 15:00–18:00: the design's default.
  DEFAULT_HOURS = (1..5).to_h { |wday| [ wday.to_s, [ [ 600, 750 ], [ 900, 1080 ] ] ] }.freeze

  has_many :sessions, dependent: :destroy
  has_many :google_accounts, dependent: :destroy
  has_many :calendars, through: :google_accounts
  has_many :contacts, through: :google_accounts
  has_many :booking_links, dependent: :destroy
  has_many :alerts, dependent: :delete_all
  has_many :push_subscriptions, dependent: :delete_all
  belongs_to :target_calendar, class_name: "Calendar", optional: true

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :email, presence: true
  validates :time_zone, inclusion: { in: ->(_) { ActiveSupport::TimeZone.all.map(&:name) } }
  validates :second_time_zone, inclusion: { in: ->(_) { ActiveSupport::TimeZone.all.map(&:name) } }, allow_blank: true
  validates :buffer_minutes, :min_notice_minutes, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :max_per_day, numericality: { only_integer: true, greater_than: 0 }
  validates :link_minutes, inclusion: { in: BookingLink::DURATIONS }
  validates :link_window_days, numericality: { only_integer: true, in: 1..90 }
  validates :name, length: { maximum: 80 }
  validates :open_days, numericality: { only_integer: true, in: 1..30 }

  before_create { self.working_hours = DEFAULT_HOURS if working_hours.blank? }

  def self.owner = order(:id).first

  # OWNER_EMAILS decides who signs in first; after that, any Google account
  # already connected may sign in too (he uses several).
  def self.may_sign_in?(email)
    email = email.to_s.strip.downcase
    ENV.fetch("OWNER_EMAILS", "").split(",").map { it.strip.downcase }.include?(email) ||
      GoogleAccount.exists?(email:)
  end

  # His events between two moments, from every shown calendar, each once:
  # a calendar shared between two of his accounts, or an invitation sitting
  # in both his and the organiser's calendar, arrives once per copy, and
  # Google gives every copy the same id. The copy from a calendar he owns wins.
  def visible_events(from, to)
    Event.live.overlapping(from, to).where(calendar_id: calendars.shown.select(:id)).includes(:calendar).to_a
      .sort_by { [ it.calendar.access_role == "owner" ? 0 : 1, it.calendar_id ] }
      .uniq(&:google_id).sort_by(&:starts_at)
  end

  def day_start(date) = zone.local(date.year, date.month, date.day)

  # What guests see: the Google profile name, else the email's local part.
  def display_name = name.presence || email.split("@").first
  def first_name = display_name.split.first
  def initials = display_name.split.map(&:first).first(2).join.upcase

  def zone = ActiveSupport::TimeZone[time_zone]
  def second_zone = second_time_zone.presence && ActiveSupport::TimeZone[second_time_zone]

  # [[start_minute, end_minute], …] for that date's weekday.
  def hours_on(date) = Array(working_hours[date.wday.to_s])

  # Where a new booking is written: his pick, else the first calendar he can
  # write to (primary first).
  # The calendars a new event or booking may go in, grouped by account for a
  # picker: shown ones (plus `keep`, if hidden), the main one first, then
  # A–Z; a calendar shared between his accounts once, under the account
  # that owns it.
  def writable_calendars_by_account(keep: nil)
    list = calendars.writable.includes(:google_account).to_a.select { it.shown || it.id == keep }
      .sort_by { [ it.access_role == "owner" ? 0 : 1, it.google_account_id ] }.uniq(&:google_id)
    list.group_by(&:google_account).sort_by { |account, _| account.id }
      .map { |account, cals| [ account, cals.sort_by { [ it.primary ? 0 : 1, it.name.downcase ] } ] }
  end

  def booking_calendar
    target_calendar || calendars.writable.order(primary: :desc, id: :asc).first
  end
end
