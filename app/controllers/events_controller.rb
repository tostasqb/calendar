# One event (design: the phone's event sheet): when, where, the Meet link,
# notes, who's coming, and his answer when it's an invitation.
#
# Found by Google's id, which survives a full re-sync (row ids don't), so a
# notification's link keeps working. The same event can sit in several of
# his calendars (shared, or invited on two accounts): the copy in a calendar
# he owns wins.
class EventsController < ApplicationController
  ANSWERS = %w[accepted declined tentative].freeze

  before_action :set_event, except: %i[new create context]
  before_action :editable!, only: %i[edit update destroy]

  # Three ways in: an empty slot (?date&start), a person (?guest=email: his
  # next open times to pick from), or "More options" on the desk's quick card
  # (?event_form[…]: what was typed there, carried into the whole form).
  def new
    user = Current.user
    defaults = { user:, calendar_id: user.booking_calendar&.id, minutes: 30, client_id: EventForm.new_client_id }
    if params[:event_form].present?
      @form = EventForm.new(defaults.merge(form_params.to_h.symbolize_keys.except(:scope)).merge(user:))
      @form.client_id = EventForm.new_client_id unless @form.client_id.to_s.match?(/\A[a-v0-9]{26}\z/)
      @whole = true
      return
    end
    date = params[:date].present? ? (Date.iso8601(params[:date]) rescue Date.current) : Date.current
    start = params[:start].to_s[/\A([01]\d|2[0-3]):[0-5]\d\z/] || (date == Date.current ? (Time.current + 1.hour).beginning_of_hour.strftime("%H:%M") : "10:00")
    @form = EventForm.new(**defaults, date:, start:)
    if (@guest = People.new(user).find(params[:guest]))
      @times = OpenTimes.new(user).next(minutes: @form.minutes)
      first = @times.values.first&.first
      @form.assign_attributes(guests: @guest.email, meet: true, date: first&.to_date || date, start: first ? helpers.hm(first) : start)
    end
    @from_plus = params[:start].blank? && @guest.nil?
    @whole = @from_plus || @guest.present? # the card is for a clicked slot
  end

  def create
    @form = EventForm.new(form_params.merge(user: Current.user))
    return render(:new, status: :unprocessable_content) unless @form.valid?
    event = EventWriter.new(Current.user).create(@form)
    flash[:notice] = saved_notice(event, "Added")
    done(event)
  rescue EventWriter::Failed
    flash.now[:alert] = "Google didn't take it. Try again in a moment."
    render :new, status: :unprocessable_content
  end

  # Where the event being made would land (the form's side panel): that
  # day's events with it slotted in, and what it overlaps. Reloaded as the
  # day, time or length change (event_context_controller.js).
  def context
    user = Current.user
    @date = Date.iso8601(params[:date].to_s) rescue Date.current
    start = params[:start].to_s[/\A([01]\d|2[0-3]):[0-5]\d\z/]
    minutes = params[:minutes].to_i.clamp(5, 24 * 60)
    @all_day = params[:all_day] == "1"
    @from = @all_day || start.nil? ? nil : user.zone.local(@date.year, @date.month, @date.day, *start.split(":").map(&:to_i))
    @to = @from && @from + minutes.minutes
    @events = user.visible_events(user.day_start(@date), user.day_start(@date + 1)).reject { it.google_id == params[:except] }
    # What it overlaps: anything that takes his time, also in calendars he
    # hides from the week (Availability counts those too).
    @clashes = if @from
      Event.live.overlapping(@from, @to).where(calendar_id: user.calendars.blocking.select(:id)).includes(:calendar).to_a
        .select { it.blocks? && !it.all_day && it.google_id != params[:except] }.uniq(&:google_id)
    else
      []
    end
    render layout: false
  end

  def edit
    @form = EventForm.from(@event, Current.user)
  end

  def update
    @form = EventForm.new(form_params.merge(user: Current.user, event: @event, calendar_id: @event.calendar_id))
    return render(:edit, status: :unprocessable_content) unless @form.valid?
    event = EventWriter.new(Current.user).update(@event, @form)
    flash[:notice] = saved_notice(event, "Saved")
    done(event)
  rescue EventWriter::Failed
    flash.now[:alert] = "Google didn't take it. Try again in a moment."
    render :edit, status: :unprocessable_content
  end

  def destroy
    date = @event.starts_at.to_date
    all = params[:scope] == "all"
    EventWriter.new(Current.user).delete(@event, all:)
    flash[:notice] = "#{all ? "Deleted every date" : "Deleted"}#{" · Google tells the guests" if @event.attendees.any?}."
    return render(turbo_stream: helpers.turbo_stream_action_tag(:visit, url: calendar_return, "visit-action": "replace")) if turbo_frame_request?
    redirect_to day_path(date), status: :see_other
  rescue GoogleCalendar::Error, Faraday::Error
    redirect_to event_path(@event.google_id), alert: "Google didn't delete it. Try again in a moment.", status: :see_other
  end

  def show
    @link = @event.booking_link
    @my_emails = Current.user.google_accounts.pluck(:email).map(&:downcase)
  end

  # His answer to an invitation, written to Google on the copy he was invited
  # with; the local copy follows at once so the page shows it.
  def reply
    answer = params[:answer].to_s
    return head :unprocessable_content unless answer.in?(ANSWERS) && @event.invitation?

    calendar = @event.calendar
    mine = Current.user.google_accounts.pluck(:email).map(&:downcase)
    attendees = @event.attendees.map { it["email"].to_s.downcase.in?(mine) ? it.merge("responseStatus" => answer) : it }
    if calendar.google_account.connected?
      calendar.google_account.client.patch_event(calendar.google_id, @event.google_id, { attendees: attendees.map { it.slice("email", "responseStatus", "displayName") } })
    end
    Event.where(google_id: @event.google_id, calendar: Current.user.calendars).update_all(
      response_status: answer, attendees:, transparent: answer == "declined")
    flash[:notice] = REPLIED.fetch(answer)
    return done(@event) if turbo_frame_request?
    # Back where he answered (the Inbox, the event), to answer the next.
    redirect_back_or_to event_path(@event.google_id), status: :see_other
  rescue GoogleCalendar::Error, Faraday::Error
    redirect_to event_path(@event.google_id), alert: "Google didn't take the answer. Try again in a moment.", status: :see_other
  end

  REPLIED = { "accepted" => "You're going.", "declined" => "You declined.", "tentative" => "You said maybe." }.freeze

  private

  # Saved from the desk's card or the phone's sheet: the view it was opened
  # on comes back as it was, the event in it, replacing its own history entry
  # (no second copy of the same view to go Back through). From its own page,
  # the event's page.
  def done(event)
    if turbo_frame_request?
      render turbo_stream: helpers.turbo_stream_action_tag(:visit, url: calendar_return, "visit-action": "replace")
    else
      redirect_to event_path(event.google_id), status: :see_other
    end
  end

  # The calendar page the card or sheet was opened on (the view it was on),
  # without an ?e= that would open an event again on arrival.
  def calendar_return
    uri = URI.parse(request.referer.to_s) rescue nil
    path = uri&.path.to_s
    path = week_path(Date.current.beginning_of_week) unless path.match?(%r{\A/(week|day|3days|month)/[\d-]+\z})
    query = Rack::Utils.parse_query(uri&.query.to_s).except("e")
    query.empty? ? path : "#{path}?#{query.to_query}"
  end

  def form_params
    params.expect(event_form: [ :title, :calendar_id, :date, :start, :minutes, :all_day, :days, :guests, :meet, :location, :description, :reminder,
      :client_id, :repeat, :repeat_interval, :repeat_freq, :repeat_monthly, :repeat_end, :repeat_until, :repeat_count, :scope, repeat_days: [] ])
  end

  # His own events in calendars he can write to; a booked call moves or
  # cancels through its link (Booker), an invitation is answered, not edited.
  def editable!
    return if @event.mine && @event.calendar.writable? && !@event.booking_link_id
    redirect_to event_path(@event.google_id), alert: "This one is edited where it came from.", status: :see_other
  end

  # Saved, and a heads-up when it lands on something that takes his time.
  def saved_notice(event, verb)
    clash = Current.user.visible_events(event.starts_at, event.ends_at).find { it.google_id != event.google_id && it.blocks? && !it.all_day }
    clash ? "#{verb}. Heads-up: it overlaps #{clash.title.presence || "another event"} (#{helpers.hm(clash.starts_at)})." : "#{verb}."
  end

  def set_event
    copies = Event.where(google_id: params[:google_id], calendar: Current.user.calendars).includes(:calendar).to_a
    # The organiser's own copy first (when he invited another of his accounts,
    # that's the one Google lets him change), then a calendar he owns.
    @event = copies.min_by do |copy|
      [ copy.organizer_email.to_s.casecmp?(copy.calendar.google_account.email) ? 0 : 1,
        copy.calendar.access_role == "owner" ? 0 : 1, copy.calendar.shown ? 0 : 1, copy.id ]
    end
    return if @event
    gone = "That event isn't in your calendars any more."
    return redirect_to(root_path, alert: gone) unless turbo_frame_request?
    render html: helpers.turbo_frame_tag(helpers.in_frame || "quick") { helpers.tag.p(gone, class: "flash flash--alert panel-flash") }, layout: false
  end
end
