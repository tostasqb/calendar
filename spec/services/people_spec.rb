require "rails_helper"

# Everyone he knows, by address: saved Google contacts and everyone in his
# events. Spec time: Tue 1 Dec 2026, 10:00 Lisbon.
RSpec.describe People do
  let(:user) { create(:user) }
  let(:account) { create(:google_account, user:, email: "me@example.com") }
  let(:calendar) { create(:calendar, google_account: account) }
  let(:people) { described_class.new(user) }

  def meeting(day, *guests, calendar: self.calendar, **extra)
    attendees = [ { "email" => "me@example.com", "organizer" => true } ] + guests.map { |name, email| { "email" => email, "displayName" => name } }
    create(:event, calendar:, attendees:, starts_at: Time.zone.local(2026, 11, 1, 10) + day.days, **extra)
  end

  def contact(name, *emails, organization: nil)
    account.contacts.create!(resource_name: "people/#{emails.first}", name:, email: emails.first, emails:, organization:)
  end

  it "finds people he's met and saved contacts, accents and case aside" do
    meeting(10, [ "Inês Moura", "ines@example.com" ])
    contact("Sofía Gil", "sofia@ondas.example", organization: "Ondas")
    expect(people.search("ines").map(&:email)).to eq([ "ines@example.com" ])
    expect(people.search("SOFIA").map(&:name)).to eq([ "Sofía Gil" ])
    expect(people.search("ondas").map(&:email)).to eq([ "sofia@ondas.example" ])
    expect(people.search("s")).to eq([])
  end

  it "merges a contact with the person he meets: the contact's name, the meetings' counts" do
    meeting(10, [ "sofia", "sofia@atlas.example" ])
    meeting(40, [ "sofia", "sofia@atlas.example" ])
    contact("Sofia Marques", "sofia@atlas.example", organization: "Atlas")
    person = people.find("sofia@atlas.example")
    expect(person).to have_attributes(name: "Sofia Marques", organization: "Atlas", meetings: 1, saved: true)
    expect(person.next_at).to eq(Time.zone.local(2026, 12, 11, 10))
    expect(person.last_at).to eq(Time.zone.local(2026, 11, 11, 10))
  end

  it "puts whoever he meets next first" do
    meeting(-5, [ "Ana Silva", "ana@example.com" ])
    meeting(-3, [ "Ana Silva", "ana@example.com" ])
    meeting(45, [ "Ana Costa", "ana.costa@example.com" ])
    contact("Ana Zed", "zed@example.com")
    expect(people.search("ana").map(&:email)).to eq([ "ana.costa@example.com", "ana@example.com", "zed@example.com" ])
  end

  it "leaves out him, rooms and groups, and other people's calendars' guests" do
    meeting(10, [ "Room", "c_123@resource.calendar.google.com" ], [ "Team", "team@group.calendar.google.com" ])
    other = create(:calendar, google_account: account, access_role: "reader")
    meeting(10, [ "Their friend", "friend@example.com" ], calendar: other, mine: false)
    expect(people.search("example")).to eq([])
    expect(people.search("me@")).to eq([])
    expect(people.find("me@example.com")).to be_nil
  end

  it "counts who he meets most, and lately" do
    3.times { |i| meeting(i, [ "Rita", "rita@example.com" ]) }
    meeting(5, [ "Joao", "joao@example.com" ])
    meeting(31, [ "Next", "next@example.com" ])
    expect(people.frequent.map(&:email)).to eq([ "rita@example.com", "joao@example.com" ])
    expect(people.recent.first.email).to eq("next@example.com")
  end

  it "knows anyone by address, and who's usually there" do
    meeting(10, [ "Sofia", "sofia@atlas.example" ], [ "Pedro", "pedro@atlas.example" ])
    meeting(20, [ "Sofia", "sofia@atlas.example" ], [ "Pedro", "pedro@atlas.example" ])
    expect(people.usually_with("sofia@atlas.example").map(&:email)).to eq([ "pedro@atlas.example" ])
    expect(people.events_with("SOFIA@atlas.example").size).to eq(2)
    expect(people.find("new@example.com")).to have_attributes(email: "new@example.com", meetings: 0, saved: false)
    expect(people.find("not an address")).to be_nil
  end

  it "finds a contact by any of its addresses" do
    contact("Rita Pais", "rita@example.com", "rita.pais@example.org")
    expect(people.find("rita.pais@example.org").name).to eq("Rita Pais")
  end
end
