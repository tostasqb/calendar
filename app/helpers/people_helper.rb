module PeopleHelper
  # One line on where things stand with them: the next meeting, else the
  # last, else what Google knows (company, a saved contact).
  def person_detail(person)
    if person.next_at
      "Next: #{when_label(person.next_at)}"
    elsif person.last_at
      "Last met #{l(person.last_at.in_time_zone(Current.user.zone).to_date, format: person.last_at.year == Date.current.year ? "%-d %b" : "%-d %b %Y")}"
    else
      [ person.organization, ("In your contacts" if person.saved) ].compact.first || person.email
    end
  end

  def when_label(time)
    local = time.in_time_zone(Current.user.zone)
    day = case local.to_date
    when Date.current then "today"
    when Date.current + 1 then "tomorrow"
    else l(local.to_date, format: "%a %-d %b")
    end
    "#{day}, #{local.strftime("%H:%M")}"
  end

  # A steady colour per person (the same address, the same colour): one of
  # eight in 1_tokens.css, all holding white text at AA.
  # A guest's answer, as Google Calendar shows it: a badge on their avatar
  # (a tick, a cross, a "?"; none while they haven't answered), the words for
  # screen readers.
  REPLIES = { "accepted" => "going", "declined" => "not going", "tentative" => "maybe", "needsAction" => "hasn't answered" }.freeze

  def reply_badge(status)
    words = tag.span(REPLIES.fetch(status, REPLIES["needsAction"]), class: "visually-hidden")
    mark = case status
    when "accepted" then icon(:check, size: 10, stroke: 3.4)
    when "declined" then icon(:close, size: 10, stroke: 3.4)
    when "tentative" then "?"
    end
    safe_join([ (tag.span(mark, class: "reply-badge reply-badge--#{status}", "aria-hidden": "true") if mark), words ].compact)
  end

  # "1 going · 2 haven't answered": the badges, counted.
  def replies_summary(attendees)
    counts = attendees.map { it["responseStatus"].presence_in(REPLIES.keys) || "needsAction" }.tally
    REPLIES.keys.filter_map do |status|
      next unless (n = counts[status])
      "#{n} #{status == "needsAction" && n > 1 ? "haven't answered" : REPLIES[status]}"
    end.join(" · ")
  end

  def person_avatar(person, size: :md)
    tag.span(person.initials, class: "person-avatar person-avatar--#{size} person-avatar--c#{Zlib.crc32(person.email) % 8}", "aria-hidden": "true")
  end
end
