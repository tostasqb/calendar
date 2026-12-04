# When can the owner be booked on a given day? The heart of the app.
#
#   Availability.new(user, date).slots_for(45)   # => [Time, …]
#   Availability.new(user, date).free_windows    # => [Window, …]
#
# The rules, which the specs pin down:
# - The day is his working hours for that weekday (User#hours_on); none means
#   nothing is offered.
# - Busy is every event that blocks (Event#blocks?: timed events in blocking
#   calendars unless marked "Free"; all-day ones exactly where the calendar
#   says so, "Free" or not, since Google marks holidays "Free")
#   plus every booked link.
# - A slot of `minutes` at t is offered when [t, t + minutes) fits inside a
#   working window, starts no earlier than now + his minimum notice, and
#   [t - buffer, t + minutes + buffer) misses everything busy.
# - Starts sit on a STEP-minute grid anchored to midnight (:00 and :30), so a
#   guest sees round times, not 16:10.
# - A day already holding max_per_day bookings offers nothing.
#
# Times are built with zone.local, never by adding hours to midnight, which
# drifts an hour on DST days.
class Availability
  STEP = 30

  Window = Data.define(:starts_at, :ends_at) do
    def minutes = ((ends_at - starts_at) / 60).round
  end

  attr_reader :user, :date

  # ignoring: the booking being moved; its own time isn't in its way.
  def initialize(user, date, now: Time.current, ignoring: nil)
    @user = user
    @date = date.to_date
    @now = now
    @ignoring = ignoring
  end

  def working_windows
    user.hours_on(date).map { |from, to| Window.new(at(from), at(to)) }
  end

  def earliest = @now + user.min_notice_minutes.minutes

  def bookings
    @bookings ||= user.booking_links.booked.where(starts_at: day_start...day_end).where.not(id: @ignoring).to_a
  end

  def full? = bookings.size >= user.max_per_day

  def busy_windows
    @busy_windows ||= begin
      events = Event.live.overlapping(day_start, day_end).includes(:calendar)
        .where(calendar_id: user.calendars.blocking.select(:id))
      # The moved booking's own Google event isn't in its way either.
      events = events.where("events.booking_link_id IS DISTINCT FROM ?", @ignoring.id) if @ignoring
      (events.select(&:blocks?) + bookings).map { Window.new(it.starts_at, it.ends_at) }.sort_by(&:starts_at)
    end
  end

  def slots_for(minutes)
    return [] if full?
    user.hours_on(date).flat_map do |from, to|
      first = (from / STEP.to_f).ceil * STEP
      (first..(to - minutes)).step(STEP).map { at(it) }.select { |t| t >= earliest && clear?(t, minutes) }
    end
  end

  # What the week draws as "Open": working time minus busy (with its buffer)
  # minus what's too soon. Slivers too short for a call are left out.
  def free_windows(shortest: 15)
    return [] if full?
    windows = working_windows.map { |w| Window.new([ w.starts_at, earliest ].max, w.ends_at) }.select { it.ends_at > it.starts_at }
    busy_windows.each do |busy|
      padded = Window.new(busy.starts_at - buffer, busy.ends_at + buffer)
      windows = windows.flat_map { subtract(it, padded) }
    end
    windows.select { it.minutes >= shortest }
  end

  private

  def buffer = user.buffer_minutes.minutes

  def clear?(start, minutes)
    finish = start + minutes.minutes
    busy_windows.none? { |b| start - buffer < b.ends_at && finish + buffer > b.starts_at }
  end

  def subtract(window, busy)
    return [ window ] if busy.ends_at <= window.starts_at || busy.starts_at >= window.ends_at
    [ Window.new(window.starts_at, busy.starts_at), Window.new(busy.ends_at, window.ends_at) ].select { it.ends_at > it.starts_at }
  end

  def zone = user.zone
  def day_start = zone.local(date.year, date.month, date.day)
  def day_end = day_start.advance(days: 1)
  # Minute 1440 is the next midnight (hours that run to the end of the day).
  def at(minute)
    return day_end if minute >= 1440
    zone.local(date.year, date.month, date.day, minute / 60, minute % 60)
  end
end
