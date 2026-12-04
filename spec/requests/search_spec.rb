require "rails_helper"

RSpec.describe "Search" do
  let(:user) { create(:user) }
  let(:calendar) { create(:calendar, google_account: create(:google_account, user:)) }

  before { sign_in_as(user) }

  it "finds events by title, place, notes or guest, upcoming first then earlier, and links by guest" do
    create(:event, calendar:, title: "Dentist", starts_at: Time.zone.local(2026, 12, 3, 15), ends_at: Time.zone.local(2026, 12, 3, 16))
    create(:event, calendar:, title: "Lunch", location: "Rua do Dentista 2", starts_at: Time.zone.local(2026, 11, 20, 13), ends_at: Time.zone.local(2026, 11, 20, 14))
    create(:event, calendar:, title: "Planning", attendees: [ { "email" => "ana@lumen.pt" } ], starts_at: Time.zone.local(2026, 12, 4, 10), ends_at: Time.zone.local(2026, 12, 4, 11))
    create(:booking_link, user:, title: "Kick-off", guest_name: "Ana Lumen")

    get search_path(q: "dent")
    body = response.body
    expect(body).to include("Coming up · 1", "Earlier · 1", "Dentist", "Lunch")
    expect(body.index("Dentist")).to be < body.index("Lunch")

    get search_path(q: "lumen")
    expect(response.body).to include("Planning", "Booking links · 1", "Kick-off")
  end

  it "fills the desk's top-bar panel as he types, from the same results" do
    create(:event, calendar:, title: "Planning", attendees: [ { "email" => "irina@lumen.pt", "displayName" => "Irina Lopes" } ],
      starts_at: Time.zone.local(2026, 12, 4, 10), ends_at: Time.zone.local(2026, 12, 4, 11))
    get week_path("2026-11-30")
    expect(response.body).to include('data-controller="top-search"', 'id="search-pop"')

    get search_path(q: "irina"), headers: { "Turbo-Frame" => "search-pop" }
    expect(response.body).to include('id="search-pop"', "Irina Lopes", "Planning")
    expect(response.body).not_to include('id="results"')
    # Its links open their page, not inside the panel.
    expect(response.body).to match(/<turbo-frame[^>]*id="search-pop"[^>]*target="_top"|<turbo-frame[^>]*target="_top"[^>]*id="search-pop"/)
  end

  it "asks for two letters before searching" do
    get search_path(q: "a")
    expect(response.body).to include("Search people by name")
  end

  it "shows a repeating event once, at its next date" do
    [ 3, 10, 17 ].each { |d| create(:event, calendar:, title: "Swimming", recurring_event_id: "swim", starts_at: Time.zone.local(2026, 12, d, 11), ends_at: Time.zone.local(2026, 12, d, 12)) }
    get search_path(q: "swim")
    expect(response.body).to include("Coming up · 1", "Repeats · the next one")
  end

  it "never lets a long past crowd out what's coming" do
    130.times { |n| create(:event, calendar:, title: "Standup", starts_at: Time.zone.local(2026, 11, 30, 9) - n.days, ends_at: Time.zone.local(2026, 11, 30, 9, 15) - n.days) }
    create(:event, calendar:, title: "Standup", starts_at: Time.zone.local(2026, 12, 2, 9), ends_at: Time.zone.local(2026, 12, 2, 9, 15))
    get search_path(q: "standup")
    expect(response.body).to include("Coming up · 1")
    expect(response.body.index("Mon")).to be < response.body.index("Sun") # the latest past first: Mon 30 Nov
  end
end
