# A personal invite the owner sends: he already knows what the call is about and
# how long it is; the guest picks a time inside the window and confirms.
# Single use: once booked, the link shows the booking (and lets the guest
# move or cancel it until change_until).
class BookingLink < ApplicationRecord
  STATUSES = %w[open booked cancelled].freeze
  DURATIONS = [ 15, 20, 30, 45, 60, 90 ].freeze
  DEFAULT_WINDOW = 14.days
  MAX_OTHERS = 10

  belongs_to :user
  belongs_to :calendar, optional: true
  has_many :events, dependent: :nullify

  has_secure_token :token, length: 24

  normalizes :guest_email, with: ->(email) { email.strip.downcase }

  validates :title, presence: true, length: { maximum: 120 }
  validates :duration_minutes, numericality: { only_integer: true, in: 5..480 }
  validates :status, inclusion: { in: STATUSES }
  validates :guest_email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validates :opens_on, :closes_on, presence: true
  validate :window_makes_sense, :others_are_people

  scope :booked, -> { where(status: "booked") }
  scope :recent_first, -> { order(created_at: :desc) }

  after_initialize do
    next unless new_record?
    self.opens_on ||= Date.current
    self.closes_on ||= opens_on + DEFAULT_WINDOW
    self.duration_minutes ||= 30
  end

  STATUSES.each { |status| define_method(:"#{status}?") { self.status == status } }

  def expired? = open? && closes_on < Date.current
  def past? = booked? && ends_at.past?
  # A guest may move or cancel with the same notice a new booking needs: his
  # setting, read live, so changing it changes it for calls already booked.
  # No notice: until the call starts.
  def change_until = starts_at - user.min_notice_minutes.minutes
  def changeable? = booked? && change_until > Time.current

  def target_calendar = calendar || user.booking_calendar

  # The days a guest may pick from: the window, never before today.
  def days = ([ opens_on, Date.current ].max..closes_on).to_a

  def duration = duration_minutes.minutes

  # Who else the guest invited, by name where they gave one.
  def other_names = other_guests.map { it["name"].presence || it["email"] }

  def to_param = token

  private

  def window_makes_sense
    return unless opens_on && closes_on
    errors.add(:closes_on, :before_opens_on) if closes_on < opens_on
    errors.add(:closes_on, :too_far) if closes_on > opens_on + 90.days
  end

  def others_are_people
    return if other_guests.size <= MAX_OTHERS && other_guests.all? { it.is_a?(Hash) && it["email"].to_s.match?(URI::MailTo::EMAIL_REGEXP) }
    errors.add(:other_guests, :invalid)
  end
end
