# One event (design: the phone's event sheet): when, where, the Meet link,
# notes, who's coming, and his answer when it's an invitation.
#
# Found by Google's id, which survives a full re-sync (row ids don't), so a
# notification's link keeps working. The same event can sit in several of
# his calendars (shared, or invited on two accounts): the copy in a calendar
# he owns wins.
class EventsController < ApplicationController
  ANSWERS = %w[accepted declined tentative].freeze

  before_action :set_event

  def show
    @link = @event.booking_link
    @my_emails = Current.user.google_accounts.pluck(:email).map(&:downcase)
  end

  # His answer to an invitation, written to Google on the copy he was invited
  # with; the local copy follows at once so the page shows it.
  def reply
    answer = params[:answer].to_s
    return head :unprocessable_content unless answer.in?(ANSWERS) && @event.invitation?

    calendar = @event.calendar
    mine = Current.user.google_accounts.pluck(:email).map(&:downcase)
    attendees = @event.attendees.map { it["email"].to_s.downcase.in?(mine) ? it.merge("responseStatus" => answer) : it }
    if calendar.google_account.connected?
      calendar.google_account.client.patch_event(calendar.google_id, @event.google_id, { attendees: attendees.map { it.slice("email", "responseStatus", "displayName") } })
    end
    Event.where(google_id: @event.google_id, calendar: Current.user.calendars).update_all(
      response_status: answer, attendees:, transparent: answer == "declined")
    redirect_to event_path(@event.google_id), notice: REPLIED.fetch(answer), status: :see_other
  rescue GoogleCalendar::Error, Faraday::Error
    redirect_to event_path(@event.google_id), alert: "Google didn't take the answer. Try again in a moment.", status: :see_other
  end

  REPLIED = { "accepted" => "You're going.", "declined" => "You declined.", "tentative" => "You said maybe." }.freeze

  private

  def set_event
    copies = Event.where(google_id: params[:google_id], calendar: Current.user.calendars).includes(:calendar).to_a
    @event = copies.min_by { [ it.calendar.access_role == "owner" ? 0 : 1, it.calendar.shown ? 0 : 1, it.id ] }
    redirect_to root_path, alert: "That event isn't in your calendars any more." unless @event
  end
end
