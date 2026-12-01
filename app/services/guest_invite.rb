# The booked call as an .ics, for "Add to Apple / Outlook", and the links
# for Google and Outlook on the web.
class GuestInvite
  def initialize(link)
    @link = link
  end

  def title = "#{@link.title} · #{@link.user.display_name}"

  def details
    [ @link.notes.presence, (@link.meet_url && "Google Meet: #{@link.meet_url}") ].compact.join("\n\n")
  end

  def to_ics
    require "icalendar"
    calendar = Icalendar::Calendar.new
    calendar.event do |e|
      e.uid = "booking-#{@link.token}@#{Rails.application.routes.default_url_options[:host]}"
      e.dtstart = Icalendar::Values::DateTime.new(@link.starts_at.utc, tzid: "UTC")
      e.dtend = Icalendar::Values::DateTime.new(@link.ends_at.utc, tzid: "UTC")
      e.summary = title
      e.description = details
      e.location = @link.meet_url if @link.meet_url
    end
    calendar.publish
    calendar.to_ical
  end

  def google_url
    dates = [ @link.starts_at, @link.ends_at ].map { it.utc.strftime("%Y%m%dT%H%M%SZ") }.join("/")
    "https://calendar.google.com/calendar/render?" + { action: "TEMPLATE", text: title, dates:, details: }.to_query
  end

  def outlook_url
    "https://outlook.live.com/calendar/0/deeplink/compose?" +
      { subject: title, startdt: @link.starts_at.utc.iso8601, enddt: @link.ends_at.utc.iso8601, body: details, path: "/calendar/action/compose" }.to_query
  end
end
