# The Calendar tab and "/": opens the view used last on this device. A
# phone's first visit (the installed app starts with ?first=day) opens on
# today's Day; a desk's on this week.
class CalendarController < ApplicationController
  def show
    view = cookies[:cal_view].presence || (params[:first] == "day" ? "day" : "week")
    today = Date.current
    redirect_to case view
    when "day" then day_path(today)
    when "three" then three_days_path(today)
    when "month" then month_path(today.strftime("%Y-%m"))
    else week_path(today.beginning_of_week)
    end
  end
end
