# The week (design: Calendar · Week; desktop: the planner). On a desk, the
# grid with the rail and the side panel; on a phone, the seven days as one
# list under a strip that scrolls to each day.
class WeeksController < ApplicationController
  include CalendarScreen

  def show
    @date = params[:date] ? Date.iso8601(params[:date]) : Date.current
    @days = (@date.beginning_of_week..@date.end_of_week).to_a
    remember_view("week")
    user = Current.user
    @planner_month = @days.include?(Date.current) ? Date.current : @days.first
    @events = user.visible_events(user.day_start(@days.first), user.day_start(@days.last + 1))
    @layout = WeekLayout.new(days: @days, events: @events, zone: user.zone)
    @open = open_windows(@days)
    @next = next_event(@events) if @days.include?(Date.current)
    @swipe_paths = { prev: week_path(@days.first - 7), next: week_path(@days.first + 7) }
  rescue Date::Error
    redirect_to calendar_path
  end

  # The sidebar's "Show open slots", remembered for this browser.
  def toggle_open
    cookies.permanent[:show_open] = cookies[:show_open] == "0" ? "1" : "0"
    redirect_back_or_to root_path
  end
end
