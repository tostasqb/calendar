# Settings › Calendars (design: Calendars): each calendar's switches, and
# where new bookings go.
class Settings::CalendarsController < ApplicationController
  def index
    @accounts = Current.user.google_accounts.includes(:calendars).order(:id)
    @booking_calendar = Current.user.booking_calendar
  end

  def update
    calendar = Current.user.calendars.find(params[:id])
    calendar.update!(params.expect(calendar: %i[shown blocks all_day_blocks]))
    redirect_back_or_to settings_calendars_path, status: :see_other
  end

  def target
    calendar = Current.user.calendars.writable.find(params[:calendar_id])
    Current.user.update!(target_calendar: calendar)
    redirect_to settings_calendars_path, notice: "New bookings go to #{calendar.name}.", status: :see_other
  end
end
