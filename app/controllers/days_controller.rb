# One day, the way Today shows it (design: Today; Hugo prefers it to a time
# grid): the day's events in order, what's still open to book, all-day
# things and holidays on top. Today's own date is Today. Swipes to the days
# beside it.
class DaysController < ApplicationController
  def show
    @date = Date.iso8601(params[:date])
    return redirect_to(today_path) if @date == Date.current

    user = Current.user
    events = user.visible_events(user.day_start(@date), user.day_start(@date + 1))
    @all_day, @timed = events.partition(&:all_day)
    @holiday = @all_day.find { it.calendar.holidays? && it.blocks? }
    @open = @date < Date.current ? [] : Availability.new(user, @date).free_windows
    @swipe_paths = { prev: helpers.day_or_today_path(@date - 1), next: helpers.day_or_today_path(@date + 1) }
  rescue Date::Error
    redirect_to today_path
  end
end
