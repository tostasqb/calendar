# Tells him what a guest just did through a link: booked, moved or cancelled.
#   BookingAlerts.say(link, "booked")
module BookingAlerts
  WORDS = { "booked" => "booked", "rebooked" => "moved", "guest_cancelled" => "cancelled" }.freeze

  module_function

  def say(link, kind)
    zone = link.user.zone
    starts = link.starts_at.in_time_zone(zone)
    guest = link.guest_name.presence || link.guest_email.presence || "Your guest"
    body = "#{starts.strftime("%a %-d %b, %H:%M")}–#{link.ends_at.in_time_zone(zone).strftime("%H:%M")}"
    body = "Was #{body}" if kind == "guest_cancelled"
    body += " · “#{link.guest_message.squish.truncate(80)}”" if kind == "booked" && link.guest_message.present?
    body += " · with #{link.other_names.join(", ")}" if kind == "booked" && link.other_guests.any?
    Alert.notify(link.user, kind, key: "#{kind}:#{link.id}:#{link.starts_at.to_i}",
      title: "#{guest} #{WORDS.fetch(kind)}: #{link.title}", body:,
      url: Rails.application.routes.url_helpers.link_path(link))
  end
end
