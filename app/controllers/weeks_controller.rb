# The week: every shown calendar in one grid, with the times his booking
# links would offer drawn as "Open" (design: Main).
class WeeksController < ApplicationController
  def show
    @date = params[:date] ? Date.iso8601(params[:date]) : Date.current
    @days = (@date.beginning_of_week..@date.end_of_week).to_a
    user = Current.user
    from = user.zone.local(@days.first.year, @days.first.month, @days.first.day)
    @events = Event.live.overlapping(from, from.advance(days: 7))
      .where(calendar_id: user.calendars.shown.select(:id)).includes(:calendar).order(:starts_at).to_a
    @events = once_each(@events)
    @layout = WeekLayout.new(days: @days, events: @events, zone: user.zone)
    @show_open = cookies[:show_open] != "0"
    @open = @days.index_with { |day| day < Date.current ? [] : Availability.new(user, day).free_windows }
    @accounts = user.google_accounts.includes(:calendars).order(:id)
    @booked_this_week = user.booking_links.booked.where(starts_at: from...from.advance(days: 7)).count
    @open_minutes = @open.values.flatten.sum(&:minutes)
  rescue Date::Error
    redirect_to root_path
  end

  # The sidebar's "Show open slots", remembered for this browser.
  def toggle_open
    cookies.permanent[:show_open] = cookies[:show_open] == "0" ? "1" : "0"
    redirect_back_or_to root_path
  end

  private

  # A calendar shared between two of his accounts, or an invitation sitting in
  # both his and the organiser's calendar, arrives once per copy, and Google
  # gives every copy the same event id. Show it once, from the calendar that
  # owns it when there is one.
  def once_each(events)
    events.sort_by { [ it.calendar.access_role == "owner" ? 0 : 1, it.calendar_id ] }
      .uniq(&:google_id).sort_by(&:starts_at)
  end
end
