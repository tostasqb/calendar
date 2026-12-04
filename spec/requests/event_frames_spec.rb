require "rails_helper"

# Where the event form opens besides its own page: the phone's sheet, the
# desk's quick card, the side panel; and the ways in (a slot, a person,
# "More options"). Spec time: Tue 1 Dec 2026, 10:00 Lisbon.
RSpec.describe "The event form in a sheet, a card, a panel" do
  let(:user) { create(:user) }
  let(:account) { create(:google_account, :connected, user:, email: "me@example.com") }
  let!(:calendar) { create(:calendar, google_account: account, google_id: "me@example.com", name: "Business", access_role: "owner") }
  let(:cid) { EventForm.new_client_id }

  before { sign_in_as(user) }

  def frame(id) = { "Turbo-Frame" => id }

  it "puts a page asked for by the sheet in the sheet's frame, an edit at full height" do
    get new_event_path(date: "2026-12-03", start: "14:00"), headers: frame("sheet")
    expect(response.body).to include('<turbo-frame id="sheet"', "New event", "event-form__more")
    expect(response.body).not_to include("kind-switch", "data-sheet-full")
    create(:event, calendar:, google_id: "own", title: "Gym")
    get edit_event_path("own"), headers: frame("sheet")
    expect(response.body).to include("data-sheet-full")
  end

  it "offers Event or Booking link only from +" do
    get new_event_path, headers: frame("sheet")
    expect(response.body).to include("kind-switch")
  end

  it "starts + on the day in view: the view says which, and the form takes it" do
    get week_path("2026-12-14")
    expect(response.body).to include('data-new-date="2026-12-14"', 'data-controller="new-here"')
    get week_path("2026-11-30")
    expect(response.body).to include('data-new-date="2026-12-01"') # today, in that week
    get day_path("2026-12-18")
    expect(response.body).to include('data-new-date="2026-12-18"')
    get month_path("2027-01", day: "2027-01-12")
    expect(response.body).to include('data-new-date="2027-01-12"')

    get new_event_path(date: "2026-12-18"), headers: frame("sheet")
    expect(response.body).to include("kind-switch", 'value="2026-12-18"', 'value="10:00"')
  end

  it "keeps a booking link from +'s switch in the same dialog or sheet, and leaves it for the link once made" do
    get new_link_path, headers: frame("quick")
    expect(response.body).to include('<turbo-frame id="quick"', "data-sheet-full", "kind-switch", "New booking link")
    expect(response.body).not_to include('data-turbo-frame="_top"')
    post links_path, headers: frame("quick"), params: { booking_link: { title: "Kick-off", duration_minutes: 30,
      opens_on: "2026-12-01", closes_on: "2026-12-15", calendar_id: calendar.id } }
    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    expect(response.body).to include('action="visit"', link_path(user.booking_links.sole))
  end

  it "draws the desk's card for a clicked slot, with More options growing it into the whole form" do
    get new_event_path(date: "2026-12-03", start: "14:00"), headers: frame("quick")
    expect(response.body).to include('<turbo-frame id="quick"', "quick-card", 'formaction="/events/new"', 'data-turbo-frame="quick"')
    expect(response.body).not_to include("data-sheet-full")
    get new_event_path, headers: frame("quick")
    expect(response.body).to include("event-form__more", "data-sheet-full")
    expect(response.body).not_to include("quick-card")
  end

  it "carries what the quick card had into the whole form" do
    get new_event_path(event_form: { title: "Proposal review", date: "2026-12-03", start: "14:00", minutes: "45", guests: "sofia@atlas.example",
      meet: "1", client_id: cid, calendar_id: calendar.id }), headers: frame("quick")
    expect(response.body).to include('value="Proposal review"', 'value="14:00"', 'value="sofia@atlas.example"', %(value="#{cid}"))
    expect(response.body).to match(/id="event_form_minutes_45"[^>]*checked|checked[^>]*id="event_form_minutes_45"/)
  end

  it "meets a person at one of his open times" do
    user.update!(min_notice_minutes: 60, buffer_minutes: 0, working_hours: { "2" => [ [ 840, 1080 ] ], "3" => [ [ 600, 720 ] ] })
    get new_event_path(guest: "sofia@atlas.example"), headers: frame("sheet")
    expect(response.body).to include("Your open times", "Today", "14:00", "15:30", "Wed 2", 'value="sofia@atlas.example"')
    expect(response.body).to include('value="2026-12-01"', 'value="14:00"')
    expect(response.body).to match(/id="event_form_meet"[^>]*checked|checked[^>]*id="event_form_meet"/)
  end

  it "saving from the sheet brings the view back as it was, replacing the sheet's history step" do
    stub_request(:post, "#{GoogleStubs::API}/calendars/me%40example.com/events").with(query: hash_including({}))
      .to_return(status: 200, headers: { "Content-Type" => "application/json" },
        body: { "id" => "new1", "summary" => "Call", "organizer" => { "email" => "me@example.com", "self" => true },
                "start" => { "dateTime" => "2026-12-03T14:00:00Z" }, "end" => { "dateTime" => "2026-12-03T14:30:00Z" } }.to_json)
    post events_path, params: { event_form: { title: "Call", calendar_id: calendar.id, date: "2026-12-03", start: "14:00", minutes: "30", client_id: cid, reminder: "default" } },
      headers: frame("sheet").merge("Referer" => "http://www.example.com/day/2026-12-03")
    expect(response.body).to include('action="visit"', 'url="/day/2026-12-03"', 'visit-action="replace"')
  end
end
