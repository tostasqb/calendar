# The week: every shown calendar in one grid, with the times his booking
# links would offer drawn as "Open" (design: Main).
class WeeksController < ApplicationController
  def show
    @date = params[:date] ? Date.iso8601(params[:date]) : Date.current
    @days = (@date.beginning_of_week..@date.end_of_week).to_a
    user = Current.user
    from = user.day_start(@days.first)
    @events = user.visible_events(from, from.advance(days: 7))
    @layout = WeekLayout.new(days: @days, events: @events, zone: user.zone)
    @show_open = cookies[:show_open] != "0"
    @open = @days.index_with { |day| day < Date.current ? [] : Availability.new(user, day).free_windows }
    @accounts = user.google_accounts.includes(:calendars).order(:id)
    @booked_this_week = user.booking_links.booked.where(starts_at: from...from.advance(days: 7)).count
    @open_minutes = @open.values.flatten.sum(&:minutes)
    @swipe_paths = { prev: week_path(@days.first - 7), next: week_path(@days.first + 7) }
  rescue Date::Error
    redirect_to root_path
  end

  # The sidebar's "Show open slots", remembered for this browser.
  def toggle_open
    cookies.permanent[:show_open] = cookies[:show_open] == "0" ? "1" : "0"
    redirect_back_or_to root_path
  end
end
