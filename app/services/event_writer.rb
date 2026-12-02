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
    absorb(calendar, item)
  end

  def update(event, form)
    calendar = event.calendar
    item = google(calendar) { |client| client.patch_event(calendar.google_id, event.google_id, form.to_google) } || local_item(event.google_id, form)
    absorb(calendar, item)
  end

  def delete(event)
    calendar = event.calendar
    google(calendar) { |client| client.delete_event(calendar.google_id, event.google_id) }
    Event.where(google_id: event.google_id, calendar: @user.calendars).delete_all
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
