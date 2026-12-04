# The people he knows: his saved Google contacts (Contact) and everyone
# he's had in an event (a guest, the organiser who invited him, whoever
# booked his link: Google lists them all as attendees). One Person per
# email address; a saved contact's name wins over an invite's.
#
#   People.new(user).search("sof")   # guests field, search
#   People.new(user).frequent        # "You meet most"
#   People.new(user).find("x@y.z")   # a person's page
#
# Met people are worked out from the events each time (one aggregate query):
# no table to keep in step, always as fresh as the sync.
class People
  Person = Data.define(:email, :name, :organization, :meetings, :last_at, :next_at, :saved) do
    def label = name.presence || email
    def first_name = label.split(/[\s@]/).first
    # "Sofia Marques" → SM; an address alone by its name part: j.araujo → JA, jaraujo → JA.
    def initials
      parts = name.present? ? name.split : email.split("@").first.split(/[._-]+/)
      parts = parts.reject(&:blank?)
      (parts.size > 1 ? parts.first(2).map(&:first).join : parts.first.to_s.first(2)).upcase
    end
  end

  # Calendars' own addresses (rooms, groups, holidays) aren't people.
  NOT_PEOPLE = /@(resource\.calendar|group\.calendar|group\.v\.calendar|calendar)\.google\.com\z|\Anoreply|\Ano-reply/i
  RECENT = 180.days

  def initialize(user, now: Time.current)
    @user = user
    @now = now
  end

  # Matches on name, company or address, accents and case aside. People he
  # meets come first (the next meeting soonest, then the most often), then
  # saved contacts A–Z.
  def search(query, limit: 8)
    q = Contact.fold(query).strip
    return [] if q.length < 2
    hits = met.values.select { |p| Contact.fold("#{p.name} #{p.email}").include?(q) }
    hits += saved_matching(q)
    rank(merge(hits)).first(limit)
  end

  def frequent(limit: 5)
    merge(met.values.select { it.meetings.positive? }).sort_by { [ -it.meetings, it.label.downcase ] }.first(limit)
  end

  # Met lately, or meeting soon: whichever is nearer now.
  def recent(limit: 8)
    merge(met.values.select { it.last_at || it.next_at })
      .sort_by { |p| [ p.last_at, p.next_at ].compact.map { (it - @now).abs }.min }.first(limit)
  end

  # Anyone by address: someone known, or a bare address (still invitable).
  def find(email)
    email = email.to_s.strip.downcase
    return unless email.match?(URI::MailTo::EMAIL_REGEXP) && !own.include?(email)
    merge([ met[email], *contacts_for([ email ]) ].compact).first ||
      Person.new(email:, name: nil, organization: nil, meetings: 0, last_at: nil, next_at: nil, saved: false)
  end

  # Their events with him, each once (a series' dates each count: it's how
  # often they meet).
  def events_with(email)
    Event.live.where(calendar_id: mine.select(:id)).where("events.mine OR events.response_status IS NOT NULL").includes(:calendar)
      .where("EXISTS (SELECT 1 FROM jsonb_array_elements(events.attendees) a WHERE lower(a->>'email') = ?)", email.downcase)
      .order(:starts_at).to_a.uniq(&:google_id)
  end

  # Who else is usually there when he meets them.
  def usually_with(email, limit: 3)
    counts = events_with(email).flat_map { |e| e.attendees.map { it["email"].to_s.downcase } }.tally
    counts.except(email.downcase, *own).reject { |address, _| address.match?(NOT_PEOPLE) }
      .sort_by { |_, n| -n }.first(limit).filter_map { |address, _| find(address) }
  end

  private

  # Everyone in his events, by address: how many meetings in the last half
  # year, the last one, the next one. Only events he's in (his own, or ones
  # he was invited to): a shared family calendar's guests aren't his.
  def met
    @met ||= begin
      sql = <<~SQL
        SELECT lower(a->>'email') AS email, max(a->>'displayName') AS name,
          count(DISTINCT e.google_id) FILTER (WHERE e.starts_at < :now AND e.starts_at > :since) AS meetings,
          max(e.starts_at) FILTER (WHERE e.starts_at < :now) AS last_at,
          min(e.starts_at) FILTER (WHERE e.starts_at >= :now) AS next_at
        FROM events e CROSS JOIN LATERAL jsonb_array_elements(e.attendees) a
        WHERE e.calendar_id IN (:calendars) AND e.status <> 'cancelled' AND (e.mine OR e.response_status IS NOT NULL)
          AND a->>'email' IS NOT NULL
        GROUP BY 1
      SQL
      rows = Event.connection.select_all(Event.sanitize_sql([ sql, { now: @now, since: @now - RECENT, calendars: mine.pluck(:id).presence || [ 0 ] } ]))
      rows.reject { own.include?(it["email"]) || it["email"].match?(NOT_PEOPLE) }.to_h do |row|
        [ row["email"], Person.new(email: row["email"], name: row["name"].presence, organization: nil, meetings: row["meetings"].to_i,
            last_at: time(row["last_at"]), next_at: time(row["next_at"]), saved: false) ]
      end
    end
  end

  def saved_matching(q)
    @user.contacts.where("contacts.search_text LIKE ?", "%#{Contact.sanitize_sql_like(q)}%").limit(50).flat_map { as_people(it) }
  end

  def contacts_for(emails)
    @user.contacts.where("contacts.emails ?| array[:emails]", emails:).flat_map { as_people(it) }.select { it.email.in?(emails) }
  end

  # A contact with two addresses is findable by either; it shows as its
  # first one unless the other is the one he meets with.
  def as_people(contact)
    contact.emails.map do |email|
      Person.new(email:, name: contact.name, organization: contact.organization, meetings: 0, last_at: nil, next_at: nil, saved: true)
    end
  end

  # One Person per address: the contact's name and company, the events' counts.
  def merge(people)
    people.group_by(&:email).map do |email, same|
      seen = met[email]
      contact = same.find(&:saved)
      Person.new(email:, name: contact&.name.presence || seen&.name || same.filter_map(&:name).first, organization: contact&.organization,
        meetings: seen&.meetings.to_i, last_at: seen&.last_at, next_at: seen&.next_at, saved: contact.present?)
    end
  end

  def rank(people)
    people.sort_by { |p| [ p.next_at ? 0 : 1, p.next_at || @now, -p.meetings, p.last_at ? 0 : 1, p.label.downcase ] }
  end

  def mine = @user.calendars
  def own = @own ||= @user.google_accounts.pluck(:email).map(&:downcase)
  def time(value) = value && (value.is_a?(String) ? Time.zone.parse(value) : value)
end
