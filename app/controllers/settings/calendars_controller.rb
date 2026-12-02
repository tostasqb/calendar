# Settings › Calendars (design: Calendars): each calendar's switches, and
# where new bookings go.
class Settings::CalendarsController < ApplicationController
  def index
    @accounts = Current.user.google_accounts.includes(:calendars).order(:id)
    @booking_calendar = Current.user.booking_calendar
  end

  def update
    calendar = Current.user.calendars.find(params[:id])
    attrs = params.expect(calendar: %i[shown blocks all_day_blocks notify custom_color])
    attrs[:custom_color] = attrs[:custom_color].to_s.downcase.presence if attrs.key?(:custom_color) # "" = back to Google's
    calendar.update!(attrs)
    redirect_back_or_to settings_calendars_path, status: :see_other
  end

  def target
    calendar = Current.user.calendars.writable.find(params[:calendar_id])
    Current.user.update!(target_calendar: calendar)
    # No flash: the radio shows the choice, and a banner up top would shift
    # the page under him while he is scrolled down to the calendar.
    redirect_to settings_calendars_path, status: :see_other
  end
end
