module ApplicationHelper
  ICONS = {
    left: '<path d="M15 18l-6-6 6-6"/>',
    right: '<path d="M9 18l6-6-6-6"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    link: '<path d="M10 13a5 5 0 0 0 7.5.5l3-3a5 5 0 0 0-7-7l-1.7 1.7"/><path d="M14 11a5 5 0 0 0-7.5-.5l-3 3a5 5 0 0 0 7 7l1.7-1.7"/>',
    video: '<rect x="2" y="6" width="14" height="12" rx="2"/><path d="M16 10l6-3v10l-6-3z"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    globe: '<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18"/>',
    clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    close: '<path d="M6 6l12 12M18 6L6 18"/>',
    copy: '<rect x="9" y="9" width="12" height="12" rx="2"/><path d="M5 15V5a2 2 0 0 1 2-2h8"/>',
    mail: '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 7l9 6 9-6"/>',
    chat: '<path d="M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12z"/>',
    bell: '<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10.3 21a1.94 1.94 0 0 0 3.4 0"/>',
    pin: '<path d="M12 21s-7-6.2-7-11.5a7 7 0 0 1 14 0C19 14.8 12 21 12 21z"/><circle cx="12" cy="9.5" r="2.5"/>',
    people: '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0"/><path d="M16 4.5a3.5 3.5 0 0 1 0 7M21.5 20a6.5 6.5 0 0 0-4-6"/>',
    external: '<path d="M14 4h6v6M20 4l-9 9"/><path d="M18 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h5"/>',
    share: '<path d="M12 3v12M8 7l4-4 4 4"/><path d="M5 12v7a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-7"/>',
    sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M2 12h2M20 12h2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>',
    calendar: '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>',
    settings: '<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M4.9 19.1L7 17M17 7l2.1-2.1"/>'
  }.freeze

  ALERT_ICONS = {
    "booked" => :link, "rebooked" => :link, "guest_cancelled" => :close, "guest_declined" => :close, "conflict" => :clock,
    "invitation" => :mail, "reply" => :chat, "added" => :plus, "moved" => :clock, "cancelled" => :close, "reminder" => :bell
  }.freeze

  # Stroke icons inline, decorative unless labelled by their button.
  def icon(name, size: 16, stroke: 2)
    tag.svg(ICONS.fetch(name).html_safe, width: size, height: size, viewBox: "0 0 24 24", fill: "none",
      stroke: "currentColor", "stroke-width": stroke, "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": "true")
  end

  # The grid's gutter: "9h", or "9h30" in a zone half an hour off.
  def hour_label(time, zone = nil)
    t = zone ? time.in_time_zone(zone) : time
    t.min.zero? ? "#{t.hour}h" : "#{t.hour}h#{t.strftime("%M")}"
  end

  def hm(time, zone = nil) = (zone ? time.in_time_zone(zone) : time).strftime("%H:%M")

  def duration_label(minutes)
    return "#{minutes} min" if minutes < 60
    hours, rest = minutes.divmod(60)
    rest.zero? ? "#{hours} h" : "#{hours} h #{rest}"
  end

  # Day, Week, Month and an event's page belong to the Calendar tab; the
  # "+" forms don't.
  def calendar_screen? = controller_name.in?(%w[weeks days months]) || (controller_name == "events" && action_name == "show")

  # How his answer to an invitation shows (as in Google): not answered is an
  # outline, maybe a dashed one, declined is struck through.
  def answer_class(event)
    return unless event.invitation?
    { "needsAction" => "is-pending", "tentative" => "is-maybe", "declined" => "is-declined" }[event.response_status]
  end

  def answer_note(event)
    { "is-pending" => " · not answered", "is-maybe" => " · maybe", "is-declined" => " · declined" }[answer_class(event)].to_s
  end

  # <optgroup> per account for the "Goes in" / "Calendar" pickers.
  def calendar_options(user, selected)
    groups = user.writable_calendars_by_account(keep: selected).map do |account, cals|
      [ account.email, cals.map { [ it.primary && it.name.casecmp?(account.email) ? "Main calendar" : it.name, it.id ] } ]
    end
    grouped_options_for_select(groups, selected)
  end

  def nav_link(label, path, current:)
    link_to label, path, "aria-current": (current ? "page" : nil)
  end

  # A calendar's colour for --cal (Google hex, validated: it ends up in CSS).
  def cal_style(calendar, extra = {})
    color = calendar.display_color.match?(/\A#\h{6}\z/) ? calendar.display_color : Calendar::FALLBACK_COLOR
    { "--cal": color }.merge(extra).map { |k, v| "#{k}: #{v}" }.join("; ")
  end

  # "iPhone · Safari", "Mac · Chrome": enough to tell his devices apart.
  def device_label(agent)
    agent = agent.to_s
    device = { /iPhone/ => "iPhone", /iPad/ => "iPad", /Android/ => "Android", /Macintosh/ => "Mac", /Windows/ => "Windows" }.find { agent.match?(it.first) }&.last || "Browser"
    browser = { /Edg\// => "Edge", /Firefox/ => "Firefox", /Chrome/ => "Chrome", /Safari/ => "Safari" }.find { agent.match?(it.first) }&.last
    [ device, browser ].compact.join(" · ")
  end

  # Google keeps notes as light HTML (or plain text from phones). Only a few
  # tags survive; links open elsewhere; plain text keeps its lines.
  def event_notes(text)
    html = text.match?(/<[a-z][\s\S]*>/i) ? text : simple_format(h(text))
    sanitize(auto_link_urls(html), tags: %w[a b strong i em u br p ul ol li], attributes: %w[href])
      .gsub("<a ", '<a target="_blank" rel="noopener" ').html_safe
  end

  def auto_link_urls(html) = html.to_s.gsub(%r{(?<!["'>=])(https?://[^\s<]+)}) { %(<a href="#{$1}">#{$1}</a>) }

  # "in 25 min", "in 2 h", "in 1 h 10".
  def next_in(seconds)
    minutes = (seconds / 60.0).ceil
    minutes < 60 ? "in #{minutes} min" : "in #{duration_label(minutes)}"
  end

  # When, and for whom it's another hour (a guest elsewhere), or where.
  def next_card_meta(event, link)
    day = event.starts_at.to_date == Date.current ? "" : "Tomorrow, "
    parts = [ "#{day}#{hm(event.starts_at)}–#{hm(event.ends_at)}" ]
    guest_zone = link&.guest_time_zone.presence && ActiveSupport::TimeZone[link.guest_time_zone]
    if guest_zone && guest_zone.utc_offset != Current.user.zone.utc_offset
      parts << "#{hm(event.starts_at, guest_zone)} for #{link.guest_name.to_s.split.first.presence || "them"}"
    elsif event.location.present?
      parts << event.location
    end
    parts << "booked via your link" if event.booking_link_id
    parts.join(" · ")
  end

  # "4 events, first at 09:30 · 1 call booked"
  def tomorrow_summary(events)
    return "Nothing yet" if events.empty?
    timed = events.reject(&:all_day)
    parts = [ pluralize(events.size, "event") + (timed.any? ? ", first at #{hm(timed.first.starts_at)}" : "") ]
    calls = events.count(&:booking_link_id)
    parts << "#{pluralize(calls, "call")} booked" if calls.positive?
    parts.join(" · ")
  end

  # "LIS", "MAD": which column of the grid's gutter is which city.
  def zone_city(zone) = zone.name.split("/").last.delete(" ").first(3).upcase

  # Swiping onto today lands on Today, not on a Day that looks like it.
  def day_or_today_path(date) = date == Date.current ? today_path : day_path(date)

  def zone_abbr(zone) = zone.tzinfo.abbreviation rescue zone.name
end
