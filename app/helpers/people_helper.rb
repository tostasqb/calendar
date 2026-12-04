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
  def person_avatar(person, size: :md)
    tag.span(person.initials, class: "person-avatar person-avatar--#{size} person-avatar--c#{Zlib.crc32(person.email) % 8}", "aria-hidden": "true")
  end
end
