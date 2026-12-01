# A mirror of one Google event (an instance, for recurring ones: synced with
# singleEvents=true). All-day events span whole days in the owner's zone.
class Event < ApplicationRecord
  belongs_to :calendar
  belongs_to :booking_link, optional: true

  scope :live, -> { where.not(status: "cancelled") }
  scope :overlapping, ->(from, to) { where("events.starts_at < ? AND events.ends_at > ?", to, from) }

  # The rule the owner should be able to state: timed events block; all-day ones
  # only when their calendar says so; "Free" events and hidden-from-booking
  # calendars never do.
  def blocks?
    return false if transparent || status == "cancelled" || !calendar.blocks
    !all_day || calendar.all_day_blocks
  end
end
