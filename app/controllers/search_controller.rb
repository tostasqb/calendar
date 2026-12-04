# Search (phone: the magnifier in the Calendar header; desk: the top bar):
# people first (his saved contacts and everyone he's met: People), then his
# events by title, place, notes or guest, and his booking links by title or
# guest. With nothing typed: the people he meets most, and lately. Upcoming first, then the past (from what the sync holds:
# a month back at the first sync, everything since); a repeating event
# shows once.
class SearchController < ApplicationController
  LIMIT = 40

  def index
    @q = params[:q].to_s.strip.first(100)
    user = Current.user
    people = People.new(user)
    if @q.length < 2
      @frequent = people.frequent
      @recent = people.recent(limit: 6)
      return
    end

    @people = people.search(@q, limit: 6)
    like = "%#{Event.sanitize_sql_like(@q)}%"
    matches = Event.live.where(calendar_id: user.calendars.shown.select(:id)).includes(:calendar)
      .where("events.title ILIKE :q OR events.location ILIKE :q OR events.description ILIKE :q OR events.attendees::text ILIKE :q", q: like)
    # Each side from its own end (the next ones, the latest ones), so a long
    # past never crowds out what's coming. A series once: its next date, or
    # in the past its last one.
    @upcoming = once(matches.where("events.ends_at >= ?", Time.current).order(:starts_at).limit(LIMIT * 5))
    @past = once(matches.where("events.ends_at < ?", Time.current).order(starts_at: :desc).limit(LIMIT * 5), latest_first: true)
    @links = user.booking_links.where("title ILIKE :q OR guest_name ILIKE :q OR guest_email ILIKE :q", q: like).recent_first.limit(10)
  end

  private

  # Each event once (the copy in a calendar he owns), each series once.
  def once(scope, latest_first: false)
    events = scope.to_a.sort_by { [ it.calendar.access_role == "owner" ? 0 : 1, it.calendar_id ] }.uniq(&:google_id).sort_by(&:starts_at)
    (latest_first ? events.reverse : events).uniq { it.recurring_event_id || it.google_id }.first(LIMIT)
  end
end
