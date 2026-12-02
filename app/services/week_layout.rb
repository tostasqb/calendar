# Geometry for the week grid: which hours it spans, and where each timed
# event sits in its day (minutes from the top, and side-by-side columns when
# events overlap). All-day events go in their own row.
class WeekLayout
  Block = Data.define(:event, :top, :length, :column, :columns)
  Span = Data.define(:top, :length)

  attr_reader :days, :zone

  def initialize(days:, events:, zone:, first_hour: 8, last_hour: 20)
    @days = days
    @events = events
    @zone = zone
    @first_hour = first_hour
    @last_hour = last_hour
  end

  # Widened to fit the week's earliest and latest timed events.
  def hours
    @hours ||= begin
      timed = @events.reject(&:all_day)
      first = [ @first_hour, *timed.map { [ day_start(it.starts_at.in_time_zone(zone).to_date), it.starts_at ].max.in_time_zone(zone).hour } ].min
      last = [ @last_hour, *timed.map { ending_hour(it) } ].max
      first...[ last, 24 ].min
    end
  end

  def grid_minutes = hours.size * 60

  # Up to three calendar colours for a day's dots (the phone's strip, Month).
  def dots(day) = (all_day(day) + timed(day).map(&:event)).map { it.calendar.display_color }.uniq.first(3)

  def all_day(day)
    @events.select { it.all_day && it.starts_at < day_end(day) && it.ends_at > day_start(day) }
  end

  def timed(day)
    pieces = @events.reject(&:all_day).filter_map do |event|
      from = [ event.starts_at, grid_start(day) ].max
      to = [ event.ends_at, grid_end(day) ].min
      [ event, from, to ] if to > from
    end
    columns(pieces.sort_by { |_, from, to| [ from, -to.to_i ] })
  end

  # A window of time drawn on the grid (the dashed "Open" blocks).
  def span(day, from, to)
    from = [ from, grid_start(day) ].max
    to = [ to, grid_end(day) ].min
    Span.new(minutes_between(grid_start(day), from), minutes_between(from, to)) if to > from
  end

  def now_top(day, now = Time.current)
    return unless now.in_time_zone(zone).to_date == day && now >= grid_start(day) && now < grid_end(day)
    minutes_between(grid_start(day), now)
  end

  private

  # Greedy columns inside each cluster of overlapping events.
  def columns(pieces)
    blocks = []
    cluster = []
    cluster_end = nil
    flush = lambda do
      ends = []
      placed = cluster.map do |event, from, to|
        column = ends.index { it <= from } || ends.size
        ends[column] = to
        [ event, from, to, column ]
      end
      placed.each do |event, from, to, column|
        blocks << Block.new(event, minutes_between(grid_start(from.in_time_zone(zone).to_date), from), minutes_between(from, to), column, ends.size)
      end
      cluster = []
    end
    pieces.each do |piece|
      flush.call if cluster.any? && piece[1] >= cluster_end
      cluster_end = cluster.empty? ? piece[2] : [ cluster_end, piece[2] ].max
      cluster << piece
    end
    flush.call if cluster.any?
    blocks
  end

  def ending_hour(event)
    local_end = event.ends_at.in_time_zone(zone)
    return 24 if local_end.to_date > event.starts_at.in_time_zone(zone).to_date
    local_end.min.zero? ? local_end.hour : local_end.hour + 1
  end

  def minutes_between(a, b) = ((b - a) / 60).round
  def day_start(day) = zone.local(day.year, day.month, day.day)
  def day_end(day) = day_start(day.next_day)
  def grid_start(day) = zone.local(day.year, day.month, day.day, hours.first)
  def grid_end(day) = hours.last + 1 >= 24 ? day_end(day) : zone.local(day.year, day.month, day.day, hours.last + 1)
end
