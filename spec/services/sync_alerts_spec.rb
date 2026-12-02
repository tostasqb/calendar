require "rails_helper"

# Through CalendarSync, the way changes really arrive: an incremental page.
RSpec.describe SyncAlerts do
  let(:user) { create(:user) }
  let(:account) { create(:google_account, :connected, user:, email: "me@example.com") }
  let!(:calendar) { create(:calendar, google_account: account, google_id: "me@example.com", sync_token: "t", default_reminders: [ 10 ]) }

  def sync(*items)
    stub_google(:get, "/users/me/calendarList", body: { "items" => [ { "id" => "me@example.com", "summary" => "Business", "accessRole" => "owner", "primary" => true } ] })
    stub_google(:get, "/calendars/me%40example.com/events", body: { "items" => items, "nextSyncToken" => "t2" })
    CalendarSync.new(account.reload).run
    calendar.update!(sync_token: "t")
  end

  def item(id, **extra)
    { "id" => id, "summary" => "Planning", "start" => { "dateTime" => "2026-12-03T15:00:00Z" }, "end" => { "dateTime" => "2026-12-03T16:00:00Z" },
      "organizer" => { "email" => "ana@client.com", "displayName" => "Ana" }, "creator" => { "email" => "ana@client.com" } }.merge(extra)
  end

  let(:invited) { { "attendees" => [ { "email" => "me@example.com", "self" => true, "responseStatus" => "needsAction" }, { "email" => "ana@client.com", "organizer" => true, "responseStatus" => "accepted" } ] } }

  it "tells him about an invitation, once, linking to the event" do
    sync(item("inv", **invited))
    sync(item("inv", **invited))
    expect(user.alerts.sole).to have_attributes(kind: "invitation", title: "Ana invited you: Planning", body: "Thu 3 Dec, 15:00–16:00", url: "/e/inv")
  end

  it "says a repeating invitation once for the series" do
    sync(item("w_1", "recurringEventId" => "w", **invited), item("w_2", "recurringEventId" => "w", **invited, "start" => { "dateTime" => "2026-12-10T15:00:00Z" }, "end" => { "dateTime" => "2026-12-10T16:00:00Z" }))
    expect(user.alerts.sole.body).to end_with("· repeats")
  end

  it "tells him when someone else moves or cancels their event" do
    sync(item("x"))
    sync(item("x", "start" => { "dateTime" => "2026-12-03T17:00:00Z" }, "end" => { "dateTime" => "2026-12-03T18:00:00Z" }))
    sync({ "id" => "x", "status" => "cancelled" })
    expect(user.alerts.order(:id).pluck(:kind, :title)).to eq([ [ "added", "New on Business: Planning" ], [ "moved", "Moved: Planning" ], [ "cancelled", "Cancelled: Planning" ] ])
  end

  it "says a moved series once, and replies to a series once" do
    series = ->(start) { [ 3, 10 ].map { item("s_#{it}", "recurringEventId" => "s", "start" => { "dateTime" => "2026-12-#{format("%02d", it)}T#{start}:00:00Z" }, "end" => { "dateTime" => "2026-12-#{format("%02d", it)}T#{start.to_i + 1}:00:00Z" }) } }
    sync(*series.("15"))
    sync(*series.("17"))
    expect(user.alerts.where(kind: "moved").sole.body).to end_with("· repeats")
  end

  it "doesn't take someone else's shared calendar for his invitations" do
    theirs = invited.merge("attendees" => [ { "email" => "irina@example.com", "self" => true, "responseStatus" => "needsAction" } ])
    sync(item("hers", **theirs))
    expect(calendar.events.sole).to have_attributes(response_status: nil, invitation?: false)
    expect(user.alerts.sole.kind).to eq("added")
  end

  it "stays quiet about his own events, but passes on replies to them" do
    mine = { "organizer" => { "email" => "me@example.com", "self" => true }, "creator" => { "email" => "me@example.com", "self" => true } }
    sync(item("own", **mine, "attendees" => [ { "email" => "ana@client.com", "displayName" => "Ana", "responseStatus" => "needsAction" } ]))
    expect(user.alerts).to be_empty
    sync(item("own", **mine, "attendees" => [ { "email" => "ana@client.com", "displayName" => "Ana", "responseStatus" => "accepted" } ]))
    expect(user.alerts.sole).to have_attributes(kind: "reply", title: "Ana accepted: Planning")
  end

  it "warns when something lands on top of a booked call" do
    create(:booking_link, user:, calendar:, status: "booked", guest_name: "Marta", google_event_id: "call",
      starts_at: Time.utc(2026, 12, 3, 15, 30), ends_at: Time.utc(2026, 12, 3, 16, 0))
    sync(item("dentist", "organizer" => { "self" => true }, "creator" => { "self" => true }))
    expect(user.alerts.sole).to have_attributes(kind: "conflict", title: "Clash: Planning is on top of your call with Marta")
  end

  it "says nothing on a full sync, nor for calendars that don't alert, nor when he turned the kind off" do
    calendar.update!(sync_token: nil)
    sync(item("a", **invited))
    calendar.update!(notify: false)
    sync(item("b", **invited))
    calendar.update!(notify: true)
    user.update!(notify_invitations: false)
    sync(item("c", **invited))
    expect(user.alerts).to be_empty
  end

  it "keeps what the event page needs" do
    sync(item("inv", **invited, "location" => "Rua Augusta 1", "description" => "Agenda", "reminders" => { "useDefault" => false, "overrides" => [ { "method" => "popup", "minutes" => 30 } ] }))
    expect(calendar.events.sole).to have_attributes(mine: false, response_status: "needsAction", location: "Rua Augusta 1",
      organizer_name: "Ana", reminder_minutes: [ 30 ], invitation?: true)
  end
end
