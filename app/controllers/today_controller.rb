# Today (design: Today): what's next, what needs an answer, the rest of the
# day, what's still open to book, and a glance at tomorrow. Swipes to the
# days beside it. The installed app opens here.
class TodayController < ApplicationController
  NEXT_WITHIN = 12.hours
  INVITES = 3

  def show
    user = Current.user
    now = Time.current
    @date = Date.current
    events = user.visible_events(user.day_start(@date), user.day_start(@date + 2))
    today, tomorrow = events.partition { it.starts_at < user.day_start(@date + 1) }

    timed = today.reject(&:all_day)
    @next = (timed + tomorrow.reject(&:all_day)).find { it.ends_at > now && it.starts_at < now + NEXT_WITHIN && !it.declined? }
    @rest = timed.select { it.ends_at > now } - [ @next ]
    @done = timed.count { it.ends_at <= now }
    @all_day = today.select(&:all_day)
    @holiday = @all_day.find { it.calendar.holidays? && it.blocks? }
    @tomorrow = tomorrow.reject(&:declined?)
    @open = Availability.new(user, @date).free_windows
    @invites = user.visible_events(now, now + 60.days).select { it.invitation? && it.response_status == "needsAction" }
      .uniq { it.recurring_event_id || it.google_id }.first(INVITES)
    @swipe_paths = { prev: day_path(@date - 1), next: day_path(@date + 1) }
  end
end
