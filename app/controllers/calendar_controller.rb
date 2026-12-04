# The Calendar tab and "/": opens the view used last on this device. A
# phone's first visit (the installed app starts with ?first=day) opens on
# today's Day; a desk's on this week. ?date= and ?e= (from a booked link's
# "See it in the calendar") open that day in that view, the event open on it.
class CalendarController < ApplicationController
  def show
    view = cookies[:cal_view].presence || (params[:first] == "day" ? "day" : "week")
    date = (Date.iso8601(params[:date].to_s) rescue Date.current)
    open = { e: params[:e].presence }.compact
    redirect_to case view
    when "day" then day_path(date, **open)
    when "three" then three_days_path(date, **open)
    when "month" then month_path(date.strftime("%Y-%m"), **open)
    else week_path(date.beginning_of_week, **open)
    end
  end
end
