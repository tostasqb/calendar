# Every minute: the reminders that are due, as alerts. The minutes come from
# Google (the event's own reminders, else its calendar's defaults), so they
# match what Google's own app would have done. A reminder missed by more
# than GRACE (the box was restarting) is dropped: late is worse than none.
class ReminderJob < ApplicationJob
  queue_as :default

  LOOKAHEAD = 7.days # covers "a week before"
  GRACE = 5.minutes

  def perform
    now = Time.current
    User.where(notify_reminders: true).find_each { remind(it, now) }
  end

  private

  def remind(user, now)
    events = Event.live.includes(:calendar)
      .where(calendar_id: user.calendars.alerting.select(:id))
      .where(starts_at: (now - GRACE)..(now + LOOKAHEAD))
      .where("events.response_status IS DISTINCT FROM 'declined'")
    events.each do |event|
      event.reminder_minutes.each do |minutes|
        due = event.starts_at - minutes.minutes
        next unless due <= now && due > now - GRACE
        Alert.notify(user, "reminder", key: "reminder:#{event.google_id}:#{event.starts_at.to_i}:#{minutes}",
          title: reminder_title(event, user), body: reminder_body(event, minutes),
          url: Rails.application.routes.url_helpers.event_path(event.google_id))
      end
    end
  end

  def reminder_title(event, user)
    title = event.title.presence || "(no title)"
    event.all_day ? title : "#{title} at #{event.starts_at.in_time_zone(user.zone).strftime("%H:%M")}"
  end

  def reminder_body(event, minutes)
    lead = case minutes
    when 0 then "Now"
    when 1...60 then "In #{minutes} min"
    when 60...1440 then "In #{minutes / 60} h#{" #{minutes % 60} min" unless (minutes % 60).zero?}"
    else "In #{minutes / 1440} day#{"s" if minutes >= 2880}"
    end
    [ lead, event.location.presence || event.calendar.name ].join(" · ")
  end
end
