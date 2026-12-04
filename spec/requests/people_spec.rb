require "rails_helper"

RSpec.describe "People" do
  let(:user) { create(:user) }
  let(:account) { create(:google_account, user:, email: "me@example.com") }
  let!(:calendar) { create(:calendar, google_account: account, google_id: "me@example.com") }

  before do
    sign_in_as(user)
    create(:event, calendar:, title: "Atlas · kick-off", starts_at: Time.zone.local(2026, 11, 20, 10),
      attendees: [ { "email" => "sofia@atlas.example", "displayName" => "Sofia Marques" }, { "email" => "pedro@atlas.example", "displayName" => "Pedro Nunes" } ])
    create(:event, calendar:, title: "Proposal review", starts_at: Time.zone.local(2026, 12, 4, 14),
      attendees: [ { "email" => "sofia@atlas.example", "displayName" => "Sofia Marques" } ])
    account.contacts.create!(resource_name: "people/1", name: "Sofía Gil", email: "sofia@ondas.example", emails: [ "sofia@ondas.example" ])
  end

  it "suggests guests as he types" do
    get people_suggest_path(q: "sof")
    names = response.parsed_body.map { it["name"] }
    expect(names).to eq([ "Sofia Marques", "Sofía Gil" ])
    expect(response.parsed_body.first["detail"]).to eq("Next: Fri 4 Dec, 14:00")
  end

  it "shows a person: what's next, what's been, who's usually there" do
    get person_path("sofia@atlas.example")
    expect(response.body).to include("Sofia Marques", "Coming up", "Proposal review", "Before · 1", "Atlas · kick-off", "Pedro Nunes",
      new_event_path(guest: "sofia@atlas.example"), "guest_email=sofia%40atlas.example")
  end

  it "searches people first, and shows who he meets with nothing typed" do
    get search_path(q: "atlas")
    expect(response.body).to include("People · 2", "Pedro Nunes", "Sofia Marques")
    get search_path
    expect(response.body).to include("You meet most", "Lately")
  end

  it "fills a booking link for them" do
    get new_link_path(guest_email: "sofia@atlas.example", guest_name: "Sofia Marques")
    expect(response.body).to include('value="sofia@atlas.example"', 'value="Sofia Marques"')
  end
end
