# A Google calendar inside a connected account, and the owner's three switches for
# it: shown on the week, blocks his booking link, and whether its all-day
# events close the whole day (only holidays, usually).
class Calendar < ApplicationRecord
  WRITABLE_ROLES = %w[owner writer].freeze
  FALLBACK_COLOR = "#2f5bd3"

  belongs_to :google_account
  has_many :events, dependent: :delete_all

  scope :shown, -> { where(shown: true) }
  scope :alerting, -> { where(shown: true, notify: true) }
  scope :blocking, -> { where(blocks: true) }
  scope :writable, -> { where(access_role: WRITABLE_ROLES) }
  scope :ordered, -> { order(primary: :desc, name: :asc) }

  def writable? = access_role.in?(WRITABLE_ROLES)
  def holidays? = google_id.include?("#holiday@")
  HEX = /\A#\h{6}\z/

  validates :custom_color, format: { with: HEX }, allow_nil: true

  # His colour if he picked one (Settings › Calendars), else Google's.
  def display_color = custom_color.presence || color.presence || FALLBACK_COLOR
end
