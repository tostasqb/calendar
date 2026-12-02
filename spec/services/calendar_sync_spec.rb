require "rails_helper"

RSpec.describe CalendarSync do
  let(:user) { create(:user) }
  let(:account) { create(:google_account, :connected, user:) }
  let(:cal_id) { "primary@example.com" }

  before do
    stub_google(:get, "/users/me/calendarList", body: { "items" => [
      { "id" => cal_id, "summary" => "Business", "backgroundColor" => "#123456", "accessRole" => "owner", "primary" => true },
      { "id" => "pt.portuguese#holiday@group.v.calendar.google.com", "summary" => "Holidays in Portugal", "accessRole" => "reader" }
    ] })
    stub_google(:get, "/calendars/pt.portuguese%23holiday%40group.v.calendar.google.com/events", body: { "items" => [
      { "id" => "h1", "summary" => "Imaculada Conceição", "start" => { "date" => "2026-12-08" }, "end" => { "date" => "2026-12-09" } }
    ], "nextSyncToken" => "h-token" })
  end

  def stub_events(items, query: hash_including({}), token: "next")
    stub_google(:get, "/calendars/primary%40example.com/events", query:, body: { "items" => items, "nextSyncToken" => token })
  end

  it "brings in calendars, timed and all-day events, and remembers the sync token" do
    stub_events([
      { "id" => "e1", "summary" => "Accountant", "start" => { "dateTime" => "2026-12-02T11:00:00Z" }, "end" => { "dateTime" => "2026-12-02T12:00:00Z" }, "htmlLink" => "https://g/e1" },
      { "id" => "e2", "summary" => "Lunch", "transparency" => "transparent", "start" => { "dateTime" => "2026-12-02T13:00:00Z" }, "end" => { "dateTime" => "2026-12-02T14:00:00Z" } },
      { "id" => "e3", "summary" => "Declined", "attendees" => [ { "email" => account.email, "self" => true, "responseStatus" => "declined" } ],
        "start" => { "dateTime" => "2026-12-02T15:00:00Z" }, "end" => { "dateTime" => "2026-12-02T16:00:00Z" } }
    ])

    described_class.new(account).run

    business = account.calendars.find_by!(google_id: cal_id)
    holidays = account.calendars.find_by!(name: "Holidays in Portugal")
    expect(business).to have_attributes(primary: true, color: "#123456", sync_token: "next", blocks: true)
    expect(holidays).to have_attributes(all_day_blocks: true, access_role: "reader")
    expect(business.events.find_by!(google_id: "e1")).to have_attributes(title: "Accountant", all_day: false, transparent: false)
    expect(business.events.find_by!(google_id: "e2").transparent).to be(true)
    expect(business.events.find_by!(google_id: "e3").transparent).to be(true)
    expect(holidays.events.sole).to have_attributes(all_day: true, starts_at: Time.zone.local(2026, 12, 8), ends_at: Time.zone.local(2026, 12, 9))
    expect(account.reload).to have_attributes(sync_error: nil, synced_at: Time.current)
  end

  it "syncs incrementally and drops cancelled events" do
    business = create(:calendar, google_account: account, google_id: cal_id, sync_token: "old")
    create(:event, calendar: business, google_id: "gone")
    stub_events([ { "id" => "gone", "status" => "cancelled" } ], query: hash_including("syncToken" => "old"), token: "newer")

    described_class.new(account).run

    expect(business.reload.sync_token).to eq("newer")
    expect(business.events).to be_empty
  end

  it "starts over in full when Google says the sync token expired" do
    business = create(:calendar, google_account: account, google_id: cal_id, sync_token: "stale")
    create(:event, calendar: business, google_id: "old-copy")
    stub_google(:get, "/calendars/primary%40example.com/events", query: hash_including("syncToken" => "stale"), status: 410, body: {})
    stub_events([ { "id" => "fresh", "start" => { "dateTime" => "2026-12-02T11:00:00Z" }, "end" => { "dateTime" => "2026-12-02T12:00:00Z" } } ],
      query: hash_including("timeMin" => 30.days.ago.utc.iso8601))

    described_class.new(account).run

    expect(business.events.pluck(:google_id)).to eq([ "fresh" ])
  end

  describe "a booked call changed in Google" do
    let(:business) { create(:calendar, google_account: account, google_id: cal_id, sync_token: "old") }
    let!(:link) do
      create(:booking_link, user:, calendar: business, status: "booked", google_event_id: "call",
        starts_at: Time.zone.local(2026, 12, 3, 16), ends_at: Time.zone.local(2026, 12, 3, 16, 30))
    end
    let(:moved) do
      { "id" => "call", "summary" => "Kick-off · Marta", "extendedProperties" => { "private" => { "bookingLinkId" => link.id.to_s } },
        "start" => { "dateTime" => "2026-12-04T10:00:00Z" }, "end" => { "dateTime" => "2026-12-04T10:30:00Z" } }
    end

    it "moves the link when he moves the event" do
      stub_events([ moved ], query: hash_including("syncToken" => "old"))
      described_class.new(account).run
      expect(link.reload).to have_attributes(status: "booked", starts_at: Time.utc(2026, 12, 4, 10), ends_at: Time.utc(2026, 12, 4, 10, 30))
    end

    it "cancels the link when he deletes the event" do
      create(:calendar, google_account: account, google_id: "personal@example.com", access_role: "owner")
      stub_google(:get, "/calendars/personal%40example.com/events/call", status: 404, body: { error: { message: "Not Found" } })
      stub_google(:get, "/calendars/personal%40example.com/events", body: { "items" => [], "nextSyncToken" => "p" })
      stub_events([ { "id" => "call", "status" => "cancelled" } ], query: hash_including("syncToken" => "old"))
      described_class.new(account).run
      expect(link.reload).to have_attributes(status: "cancelled", cancelled_at: Time.current)
    end

    it "follows the call when he moves it to another of his calendars" do
      personal = create(:calendar, google_account: account, google_id: "personal@example.com", access_role: "owner")
      stub_google(:get, "/users/me/calendarList", body: { "items" => [
        { "id" => cal_id, "summary" => "Business", "accessRole" => "owner", "primary" => true },
        { "id" => "personal@example.com", "summary" => "Personal", "accessRole" => "owner" }
      ] })
      stub_google(:get, "/calendars/personal%40example.com/events/call", body: moved.merge("status" => "confirmed"))
      stub_events([ { "id" => "call", "status" => "cancelled" } ], query: hash_including("syncToken" => "old"))
      stub_google(:get, "/calendars/personal%40example.com/events", body: { "items" => [], "nextSyncToken" => "p" })
      described_class.new(account).run
      expect(link.reload).to have_attributes(status: "booked", calendar: personal)
    end

    it "leaves a booked call as it is when another calendar can't be asked" do
      create(:calendar, google_account: account, google_id: "personal@example.com", access_role: "owner")
      stub_google(:get, "/users/me/calendarList", body: { "items" => [
        { "id" => cal_id, "summary" => "Business", "accessRole" => "owner", "primary" => true },
        { "id" => "personal@example.com", "summary" => "Personal", "accessRole" => "owner" }
      ] })
      stub_google(:get, "/calendars/personal%40example.com/events/call", status: 503, body: { error: { message: "Backend Error" } })
      stub_google(:get, "/calendars/personal%40example.com/events", body: { "items" => [], "nextSyncToken" => "p" })
      stub_events([ { "id" => "call", "status" => "cancelled" } ], query: hash_including("syncToken" => "old"))
      described_class.new(account).run
      expect(link.reload.status).to eq("booked")
      expect(account.reload.sync_error).to be_nil
    end

    it "leaves the link alone when a copy elsewhere changes" do
      other = create(:calendar, google_account: create(:google_account, :connected, user:), google_id: cal_id)
      CalendarSync.new(other.google_account).send(:apply, other, { "id" => "call", "status" => "cancelled" })
      expect(link.reload.status).to eq("booked")
    end
  end

  it "says when Google refuses the account" do
    account.update!(access_token_expires_at: 1.minute.ago)
    stub_request(:post, GoogleCalendar::Client::TOKEN_URL).to_return(status: 400, body: { error: "invalid_grant" }.to_json)

    described_class.new(account).run

    expect(account.reload.sync_error).to include("Connect it again")
  end
end
