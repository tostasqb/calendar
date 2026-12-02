# What Day, 3 days, Week and Month share: they remember themselves as the
# Calendar tab's view on this device, and know which event comes next today
# (highlighted in the grid).
module CalendarScreen
  extend ActiveSupport::Concern

  VIEWS = %w[day three week month].freeze

  included do
    helper_method :show_open?
  end

  private

  def remember_view(view)
    cookies.permanent[:cal_view] = view if view.in?(VIEWS)
  end

  def show_open? = cookies[:show_open] != "0"

  # Today's next event: the first one not over yet, not declined, starting
  # within the next twelve hours.
  def next_event(events, now = Time.current)
    events.reject(&:all_day).find { it.ends_at > now && it.starts_at < now + 12.hours && !it.declined? }
  end

  def open_windows(days)
    days.index_with { |day| day < Date.current ? [] : Availability.new(Current.user, day).free_windows }
  end
end
