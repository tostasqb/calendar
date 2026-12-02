# Writes his events to Google (the "+ Event" form, its edit, delete) and
# mirrors the answer locally at once, so the week shows it before the next
# sync. Google sends the invites (sendUpdates=all). A demo account (no
# tokens) keeps the event locally only.
#
# Anything Google or the network refuses becomes Failed, which the form shows.
# A new event carries an id chosen with the form (EventForm#client_id), so a
# second submit after a timeout finds the first one (409) instead of making
# it twice and inviting the guests again.
class EventWriter
  class Failed < StandardError; end

  def initialize(user)
    @user = user
  end

  def create(form)
    calendar = form.calendar
    item = google(calendar) { |client| insert_once(client, calendar, form) } || local_item(form.client_id, form)
    return absorb(calendar, item) unless item["recurrence"].present?

    # A series comes back as its rule; the dates arrive one by one (the sync
    # asks for single events), so fetch them now and show the first.
    resync(calendar)
    calendar.events.where(recurring_event_id: item["id"]).order(:starts_at).first || raise(Failed, "the series didn't show up")
  end

  # One date, or (form.series?) every date of a repeating event.
  def update(event, form)
    calendar = event.calendar
    if form.series?
      google(calendar) do |client|
        master = client.get_event(calendar.google_id, event.recurring_event_id)
        client.patch_event(calendar.google_id, event.recurring_event_id, form.to_google_series(master))
      end
      resync(calendar)
      return calendar.events.where(recurring_event_id: event.recurring_event_id).order(:starts_at)
        .find_by("starts_at >= ?", event.starts_at.beginning_of_day) || calendar.events.find_by(google_id: event.google_id) ||
        calendar.events.find_by(google_id: event.recurring_event_id) || event
    end
    item = google(calendar) { |client| client.patch_event(calendar.google_id, event.google_id, form.to_google) } || local_item(event.google_id, form)
    absorb(calendar, item)
  end

  def delete(event, all: false)
    calendar = event.calendar
    id = all && event.recurring_event_id ? event.recurring_event_id : event.google_id
    google(calendar) { |client| client.delete_event(calendar.google_id, id) }
    scope = Event.where(calendar: @user.calendars)
    all && event.recurring_event_id ? scope.where(recurring_event_id: id).delete_all : scope.where(google_id: id).delete_all
  end

  private

  # nil for a demo account; Failed for anything Google or the network says.
  def google(calendar)
    return unless calendar.google_account.connected?
    yield calendar.google_account.client
  rescue GoogleCalendar::Error, Faraday::Error => error
    raise Failed, error.message
  end

  def insert_once(client, calendar, form)
    client.insert_event(calendar.google_id, form.to_google.merge(id: form.client_id))
  rescue GoogleCalendar::Error => error
    raise unless error.status == 409 # made by an earlier submit of this same form
    client.get_event(calendar.google_id, form.client_id)
  end

  # The dates of a series he just saved, now. Quiet (it's his own doing),
  # and if the 5-minute sync is doing the same at this moment, its result
  # stands.
  def resync(calendar)
    google(calendar) { CalendarSync.new(calendar.google_account).sync_events(calendar, quiet: true) }
  rescue ActiveRecord::RecordNotUnique
    nil
  end

  def absorb(calendar, item)
    CalendarSync.new(calendar.google_account).absorb(calendar, item)
    calendar.events.find_by!(google_id: item["id"])
  end

  def local_item(id, form)
    times = form.all_day ? { "start" => { "date" => form.date.iso8601 }, "end" => { "date" => (form.date + form.days).iso8601 } } :
      { "start" => { "dateTime" => form.starts_at.iso8601 }, "end" => { "dateTime" => form.ends_at.iso8601 } }
    { "id" => id, "summary" => form.title, "location" => form.location, "description" => form.description,
      "organizer" => { "email" => form.calendar.google_account.email, "self" => true }, "creator" => { "email" => form.calendar.google_account.email },
      "attendees" => form.guest_emails.map { { "email" => it, "responseStatus" => "needsAction" } } }.merge(times)
  end
end
