# A personal invite the owner sends: he already knows what the call is about and
# how long it is; the guest picks a time inside the window and confirms.
# Single use: once booked, the link shows the booking (and lets the guest
# move or cancel it until CHANGE_CUTOFF before).
class BookingLink < ApplicationRecord
  STATUSES = %w[open booked cancelled].freeze
  DURATIONS = [ 15, 20, 30, 45, 60, 90 ].freeze
  DEFAULT_WINDOW = 14.days
  CHANGE_CUTOFF = 12.hours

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
  validate :window_makes_sense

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
  def changeable? = booked? && starts_at - CHANGE_CUTOFF > Time.current

  def target_calendar = calendar || user.booking_calendar

  # The days a guest may pick from: the window, never before today.
  def days = ([ opens_on, Date.current ].max..closes_on).to_a

  def duration = duration_minutes.minutes

  def to_param = token

  private

  def window_makes_sense
    return unless opens_on && closes_on
    errors.add(:closes_on, :before_opens_on) if closes_on < opens_on
    errors.add(:closes_on, :too_far) if closes_on > opens_on + 90.days
  end
end
