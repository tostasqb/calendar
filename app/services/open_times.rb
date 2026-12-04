# His next open times, for meeting someone he picked (a person's "Meet"):
# the same rules as his booking links (Availability: working hours, notice,
# buffer, the day's limit), a few days ahead, a few starts a day, spread out
# so they read as real choices (10:00, 11:30, 15:00 rather than 10:00, 10:30).
class OpenTimes
  def initialize(user, today: Date.current)
    @user = user
    @today = today
  end

  # { date => [Time, …] }, up to `days` days with room, within two weeks.
  def next(minutes:, days: 3, per_day: 4, apart: 90.minutes)
    (@today...(@today + 14)).lazy.filter_map do |date|
      picked = Availability.new(@user, date).slots_for(minutes).each_with_object([]) do |slot, chosen|
        chosen << slot if chosen.empty? || slot - chosen.last >= apart
      end.first(per_day)
      [ date, picked ] if picked.any?
    end.first(days).to_h
  end
end
