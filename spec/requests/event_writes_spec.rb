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
end
