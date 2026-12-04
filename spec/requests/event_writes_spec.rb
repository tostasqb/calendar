require "rails_helper"

RSpec.describe "Making and changing events" do
  let(:user) { create(:user) }
  let(:account) { create(:google_account, :connected, user:, email: "me@example.com") }
  let!(:calendar) { create(:calendar, google_account: account, google_id: "me@example.com", name: "Business", access_role: "owner") }

  let(:cid) { EventForm.new_client_id }

  before { sign_in_as(user) }

  def google_item(id, title:, from: "2026-12-04T14:00:00Z", to: "2026-12-04T14:45:00Z", **extra)
    { "id" => id, "summary" => title, "organizer" => { "email" => "me@example.com", "self" => true }, "creator" => { "email" => "me@example.com" },
      "start" => { "dateTime" => from }, "end" => { "dateTime" => to } }.merge(extra)
  end

  it "adds an event with guests and Meet to Google, and shows it at once" do
    inserted = stub_request(:post, "#{GoogleStubs::API}/calendars/me%40example.com/events").with(query: hash_including("sendUpdates" => "all"))
      .to_return(status: 200, headers: { "Content-Type" => "application/json" },
        body: google_item("new1", title: "Proposal review", "hangoutLink" => "https://meet.google.com/abc",
          "attendees" => [ { "email" => "sofia@atlas.pt", "responseStatus" => "needsAction" } ]).to_json)

    post events_path, params: { event_form: { title: "Proposal review", calendar_id: calendar.id, date: "2026-12-04", start: "14:00", minutes: "45",
      guests: "sofia@atlas.pt", meet: "1", reminder: "10", client_id: cid } }

    expect(inserted.with { |req|
      body = JSON.parse(req.body)
      body["id"] == cid && body["attendees"] == [ { "email" => "sofia@atlas.pt" } ] && body.dig("conferenceData", "createRequest") &&
        body.dig("start", "dateTime") == "2026-12-04T14:00:00+00:00" && body.dig("reminders", "overrides") == [ { "method" => "popup", "minutes" => 10 } ]
    }).to have_been_requested
    expect(response).to redirect_to(event_path("new1"))
    expect(calendar.events.find_by!(google_id: "new1")).to have_attributes(title: "Proposal review", meet_url: "https://meet.google.com/abc")
  end

  it "refuses what isn't an event, and calendars he can't write to" do
    reader = create(:calendar, google_account: account, access_role: "reader")
    post events_path, params: { event_form: { title: "", calendar_id: reader.id, date: "2026-12-04", start: "25:00", minutes: "30", guests: "not-an-email" } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Title can", "isn&#39;t one you can write to", "aren&#39;t all email addresses")
  end

  it "edits and deletes his own events, but not invitations or booked calls" do
    mine = create(:event, calendar:, google_id: "own", title: "Gym", starts_at: Time.zone.local(2026, 12, 4, 8), ends_at: Time.zone.local(2026, 12, 4, 9))
    stub_google(:patch, "/calendars/me%40example.com/events/own", body: google_item("own", title: "Gym, earlier", from: "2026-12-04T07:00:00Z", to: "2026-12-04T08:00:00Z"))
    patch event_path("own"), params: { event_form: { title: "Gym, earlier", date: "2026-12-04", start: "07:00", minutes: "60", reminder: "default" } }
    expect(mine.reload).to have_attributes(title: "Gym, earlier", starts_at: Time.utc(2026, 12, 4, 7))

    stub_google(:delete, "/calendars/me%40example.com/events/own")
    delete event_path("own")
    expect(calendar.events.where(google_id: "own")).to be_empty

    create(:event, calendar:, google_id: "inv", mine: false, response_status: "needsAction")
    get edit_event_path("inv")
    expect(response).to redirect_to(event_path("inv"))
  end

  it "edits what someone sharing his calendar added in Google Calendar" do
    family = create(:calendar, google_account: account, google_id: "family@group.calendar.google.com", name: "Family", access_role: "owner")
    create(:event, calendar: family, google_id: "party", title: "School party", mine: false,
      organizer_email: "family@group.calendar.google.com", creator_email: "partner@example.com")
    get event_path("party")
    expect(response.body).to include(edit_event_path("party"))
    get edit_event_path("party")
    expect(response).to have_http_status(:ok)

    # Someone else's invitation, copied to that calendar: answered, not edited.
    create(:event, calendar: family, google_id: "theirs", mine: false, organizer_email: "ana@example.com")
    get edit_event_path("theirs")
    expect(response).to redirect_to(event_path("theirs"))
  end

  describe "when Google says no, or is slow" do
    let(:params) { { event_form: { title: "Review", calendar_id: calendar.id, date: "2026-12-04", start: "14:00", minutes: "30", client_id: cid } } }

    it "keeps the form and says so" do
      stub_google(:post, "/calendars/me%40example.com/events", status: 500, body: { error: { message: "Backend Error" } })
      post events_path, params: params
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Google didn&#39;t take it", 'value="Review"')
    end

    it "finds the first one on a resubmit instead of inviting twice" do
      stub_google(:post, "/calendars/me%40example.com/events", status: 409, body: { error: { message: "The requested identifier already exists." } })
      fetched = stub_google(:get, "/calendars/me%40example.com/events/#{cid}", body: google_item(cid, title: "Review"))
      post events_path, params: params
      expect(fetched).to have_been_requested
      expect(response).to redirect_to(event_path(cid))
    end
  end

  it "keeps a multi-day all-day event's days, its time zone and its unlisted reminders when only the title changes" do
    create(:event, calendar:, google_id: "trip", title: "Trip", all_day: true, reminders: [ 15, 600 ],
      starts_at: Time.zone.local(2026, 12, 10), ends_at: Time.zone.local(2026, 12, 13))
    patched = stub_google(:patch, "/calendars/me%40example.com/events/trip",
      body: google_item("trip", title: "Trip to Porto").merge("start" => { "date" => "2026-12-10" }, "end" => { "date" => "2026-12-13" }))
    get edit_event_path("trip")
    expect(response.body).to include("As set in Google")
    patch event_path("trip"), params: { event_form: { title: "Trip to Porto", date: "2026-12-10", all_day: "1", days: "3", reminder: "keep" } }
    expect(patched.with { |req| body = JSON.parse(req.body); !body.key?("start") && !body.key?("reminders") && body["summary"] == "Trip to Porto" }).to have_been_requested
  end

  it "keeps the guests' answers on an edit" do
    create(:event, calendar:, google_id: "call", title: "Call", starts_at: Time.zone.local(2026, 12, 4, 8), ends_at: Time.zone.local(2026, 12, 4, 9),
      attendees: [ { "email" => "me@example.com", "organizer" => true, "responseStatus" => "accepted" }, { "email" => "ana@x.pt", "displayName" => "Ana", "responseStatus" => "accepted" } ])
    patched = stub_google(:patch, "/calendars/me%40example.com/events/call", body: google_item("call", title: "Call"))
    patch event_path("call"), params: { event_form: { title: "Call", date: "2026-12-04", start: "08:00", minutes: "60", guests: "ana@x.pt, rui@x.pt", reminder: "default" } }
    expect(patched.with { |req|
      JSON.parse(req.body)["attendees"] == [ { "email" => "me@example.com", "responseStatus" => "accepted" },
        { "email" => "ana@x.pt", "displayName" => "Ana", "responseStatus" => "accepted" }, { "email" => "rui@x.pt" } ]
    }).to have_been_requested
  end

  it "edits the organiser's copy when he invited another of his accounts" do
    other = create(:google_account, :connected, user:, email: "me@personal.com")
    theirs = create(:calendar, google_account: other, google_id: "me@personal.com", access_role: "owner")
    create(:event, calendar: theirs, google_id: "both", organizer_email: "me@example.com", title: "Sync")
    create(:event, calendar:, google_id: "both", organizer_email: "me@example.com", title: "Sync")
    deleted = stub_google(:delete, "/calendars/me%40example.com/events/both")
    delete event_path("both")
    expect(deleted).to have_been_requested
  end

  it "answers an invitation from the Inbox and comes back to it" do
    create(:event, calendar:, google_id: "inv", title: "Planning", mine: false, response_status: "needsAction",
      attendees: [ { "email" => "me@example.com", "responseStatus" => "needsAction" } ])
    stub_google(:patch, "/calendars/me%40example.com/events/inv")
    patch event_reply_path("inv"), params: { answer: "declined" }, headers: { "Referer" => "http://www.example.com/alerts" }
    expect(response).to redirect_to("http://www.example.com/alerts")
  end

  it "offers his calendars grouped by account, main first then A–Z, a shared one once" do
    create(:calendar, google_account: account, name: "zeta", access_role: "owner")
    create(:calendar, google_account: account, name: "Alpha", access_role: "writer")
    create(:calendar, google_account: account, name: "Hidden", access_role: "owner", shown: false)
    calendar.update!(primary: true, name: "me@example.com")
    other = create(:google_account, :connected, user:, email: "me@personal.com")
    create(:calendar, google_account: other, google_id: calendar.google_id, name: "me@example.com", access_role: "writer")
    get new_event_path
    picker = response.body[/<select[^>]*event_form_calendar_id.*?<\/select>/m]
    expect(picker.scan(/<optgroup label="([^"]+)"/).flatten).to eq([ "me@example.com" ])
    expect(picker.scan(/<option[^>]*>([^<]+)</).flatten).to eq([ "Main calendar", "Alpha", "zeta" ])
  end

  it "opens the form where he clicked, and shows where it lands" do
    get new_event_path(date: "2026-12-03", start: "14:00")
    expect(response.body).to include('value="2026-12-03"', 'value="14:00"', %(id="event_context"))
    create(:event, calendar:, title: "Workshop", starts_at: Time.zone.local(2026, 12, 3, 13), ends_at: Time.zone.local(2026, 12, 3, 15))
    get event_context_path(date: "2026-12-03", start: "14:00", minutes: "30")
    expect(response.body).to include("Thursday 3 December", "Overlaps Workshop", "This one")
    # A free slot says nothing: the empty space already said it.
    get event_context_path(date: "2026-12-03", start: "16:00", minutes: "30")
    expect(response.body).not_to include("Overlaps", "Free in")
  end

  describe "repeating events" do
    it "makes a weekly series and shows its first date" do
      inserted = stub_request(:post, "#{GoogleStubs::API}/calendars/me%40example.com/events").with(query: hash_including({}))
        .to_return(status: 200, headers: { "Content-Type" => "application/json" }, body: google_item(cid, title: "Gym", "recurrence" => [ "RRULE:FREQ=WEEKLY" ]).to_json)
      calendar.update!(sync_token: "t")
      stub_google(:get, "/calendars/me%40example.com/events", body: { "nextSyncToken" => "t2", "items" => [ 4, 11 ].map { |d|
        google_item("#{cid}_202612#{format("%02d", d)}", title: "Gym", "recurringEventId" => cid, from: "2026-12-#{format("%02d", d)}T08:00:00Z", to: "2026-12-#{format("%02d", d)}T09:00:00Z") } })
      post events_path, params: { event_form: { title: "Gym", calendar_id: calendar.id, date: "2026-12-04", start: "08:00", minutes: "60",
        repeat: "WEEKLY", repeat_until: "2027-03-01", client_id: cid, reminder: "default" } }
      expect(inserted.with { |req| JSON.parse(req.body)["recurrence"] == [ "RRULE:FREQ=WEEKLY;UNTIL=20270301T235959Z" ] }).to have_been_requested
      expect(response).to redirect_to(event_path("#{cid}_20261204"))
      expect(calendar.events.where(recurring_event_id: cid).count).to eq(2)
    end

    it "changes all dates through the series, keeping its first date, and deletes all dates" do
      calendar.update!(sync_token: "t")
      create(:event, calendar:, google_id: "gym_20261211", recurring_event_id: "gym", title: "Gym",
        starts_at: Time.zone.local(2026, 12, 11, 8), ends_at: Time.zone.local(2026, 12, 11, 9))
      stub_google(:get, "/calendars/me%40example.com/events/gym", body: google_item("gym", title: "Gym", from: "2026-12-04T08:00:00Z", to: "2026-12-04T09:00:00Z"))
      patched = stub_google(:patch, "/calendars/me%40example.com/events/gym", body: google_item("gym", title: "Gym"))
      stub_google(:get, "/calendars/me%40example.com/events", body: { "nextSyncToken" => "t2", "items" => [] })
      patch event_path("gym_20261211"), params: { event_form: { scope: "all", title: "Gym", date: "2026-12-11", start: "07:00", minutes: "60", repeat: "keep", reminder: "default" } }
      expect(patched.with { |req| JSON.parse(req.body).dig("start", "dateTime") == "2026-12-04T07:00:00+00:00" }).to have_been_requested

      deleted = stub_google(:delete, "/calendars/me%40example.com/events/gym")
      delete event_path("gym_20261211"), params: { scope: "all" }
      expect(deleted).to have_been_requested
      expect(calendar.events.where(recurring_event_id: "gym")).to be_empty
    end
  end

  describe "the repeat fields on an edit" do
    let!(:date) do
      create(:event, calendar:, google_id: "gym_20261211", recurring_event_id: "gym", title: "Gym",
        starts_at: Time.zone.local(2026, 12, 11, 8), ends_at: Time.zone.local(2026, 12, 11, 9))
    end

    it "leaves the rhythm alone when changing this date only" do
      patched = stub_google(:patch, "/calendars/me%40example.com/events/gym_20261211", body: google_item("gym_20261211", title: "Gym"))
      patch event_path("gym_20261211"), params: { event_form: { scope: "this", title: "Gym", date: "2026-12-11", start: "08:00", minutes: "60", repeat: "DAILY", reminder: "default" } }
      expect(patched.with { |req| !JSON.parse(req.body).key?("recurrence") }).to have_been_requested
    end

    it "ends the series' own rule on a new Until, keeping its rhythm" do
      calendar.update!(sync_token: "t")
      stub_google(:get, "/calendars/me%40example.com/events/gym", body: google_item("gym", title: "Gym", from: "2026-12-04T08:00:00Z", to: "2026-12-04T09:00:00Z",
        "recurrence" => [ "RRULE:FREQ=WEEKLY;BYDAY=FR" ]))
      patched = stub_google(:patch, "/calendars/me%40example.com/events/gym", body: google_item("gym", title: "Gym"))
      stub_google(:get, "/calendars/me%40example.com/events", body: { "nextSyncToken" => "t2", "items" => [] })
      patch event_path("gym_20261211"), params: { event_form: { scope: "all", title: "Gym", date: "2026-12-11", start: "08:00", minutes: "60",
        repeat: "keep", repeat_until: "2027-01-29", reminder: "default" } }
      expect(patched.with { |req| JSON.parse(req.body)["recurrence"] == [ "RRULE:FREQ=WEEKLY;BYDAY=FR;UNTIL=20270129T235959Z" ] }).to have_been_requested
    end
  end

  it "says it overlaps something in a calendar hidden from the week but still taking his time" do
    hidden = create(:calendar, google_account: account, shown: false, blocks: true)
    create(:event, calendar: hidden, title: "Physio", starts_at: Time.zone.local(2026, 12, 3, 14), ends_at: Time.zone.local(2026, 12, 3, 15))
    get event_context_path(date: "2026-12-03", start: "14:30", minutes: "30")
    expect(response.body).to include("Overlaps Physio")
  end

  it "saved from the desk's card, reloads the calendar in place" do
    stub_google(:post, "/calendars/me%40example.com/events", body: google_item(cid, title: "Review"))
    post events_path, params: { event_form: { title: "Review", calendar_id: calendar.id, date: "2026-12-04", start: "14:00", minutes: "30", client_id: cid } },
      headers: { "Turbo-Frame" => "quick", "Accept" => "text/vnd.turbo-stream.html, text/html" }
    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    expect(response.body).to include(%(action="visit"), %(url="/week/2026-11-30"), %(visit-action="replace"))
  end

  describe "in the desk's card" do
    let(:frame) { { "Turbo-Frame" => "quick", "Accept" => "text/vnd.turbo-stream.html, text/html" } }
    let(:params) { { event_form: { title: "Review", calendar_id: calendar.id, date: "2026-12-04", start: "14:00", minutes: "30", client_id: cid } } }

    it "shows Google's refusal inside the card" do
      stub_google(:post, "/calendars/me%40example.com/events", status: 500, body: { error: { message: "Backend Error" } })
      post events_path, params:, headers: frame
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to match(/<turbo-frame id="quick">\s*<p class="flash flash--alert panel-flash"[^>]*>Google didn&#39;t take it/)
    end

    it "goes back to the view it was opened on, not always the week" do
      stub_google(:post, "/calendars/me%40example.com/events", body: google_item(cid, title: "Review"))
      post events_path, params:, headers: frame.merge("Referer" => "http://www.example.com/month/2026-12?day=2026-12-04")
      expect(response.body).to include(%(url="/month/2026-12?day=2026-12-04"))
    end

    it "is a plain page, not a frame, when opened on its own (a phone)" do
      create(:event, calendar:, google_id: "own", title: "Gym")
      get event_path("own")
      expect(response.body).not_to include(%(<turbo-frame id="quick">))
      get event_path("own"), headers: { "Turbo-Frame" => "quick" }
      expect(response.body).to include(%(<turbo-frame id="quick">))
    end

    it "says inside the card when the event is gone" do
      get event_path("nope"), headers: { "Turbo-Frame" => "quick" }
      expect(response.body).to include("That event isn&#39;t in your calendars any more.")
    end
  end
end
