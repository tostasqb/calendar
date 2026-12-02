# One day on the hour grid (design: Calendar · Day). On today the past
# fades, a red line marks now and the next event stands out. Swipes to the
# days beside it.
class DaysController < ApplicationController
  include CalendarScreen

  def show
    @date = Date.iso8601(params[:date])
    remember_view("day")
    grid_for([ @date ])
    @swipe_paths = { prev: day_path(@date - 1), next: day_path(@date + 1) }
  rescue Date::Error
    redirect_to calendar_path
  end

  private

  def grid_for(days)
    user = Current.user
    @days = days
    @planner_month = days.first
    @events = user.visible_events(user.day_start(days.first), user.day_start(days.last + 1))
    @layout = WeekLayout.new(days:, events: @events, zone: user.zone)
    @open = open_windows(days)
    @next = next_event(@events) if days.include?(Date.current)
  end
end
