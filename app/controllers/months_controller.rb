# The month (design: Calendar · Month): a dot per calendar on each day and,
# on a desk, the first few titles; the chosen day's events below. Swipes to
# the months beside it.
class MonthsController < ApplicationController
  include CalendarScreen

  def show
    @month = Date.strptime(params[:month], "%Y-%m")
    remember_view("month")
    @planner_month = @month
    user = Current.user
    @weeks = (@month.beginning_of_week..@month.end_of_month.end_of_week).each_slice(7).to_a
    @day = params[:day].present? ? Date.iso8601(params[:day]) : (Date.current.all_month.cover?(@month) ? Date.current : @month)
    events = user.visible_events(user.day_start(@weeks.first.first), user.day_start(@weeks.last.last + 1))
    @layout = WeekLayout.new(days: @weeks.flatten, events:, zone: user.zone)
    @chosen = @layout.all_day(@day) + @layout.timed(@day).map(&:event).uniq
    @swipe_paths = { prev: month_path((@month << 1).strftime("%Y-%m")), next: month_path((@month >> 1).strftime("%Y-%m")) }
  rescue Date::Error
    redirect_to calendar_path
  end
end
