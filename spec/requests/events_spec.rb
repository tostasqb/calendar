require "rails_helper"

RSpec.describe "An event" do
  let(:user) { create(:user) }
  let(:account) { create(:google_account, :connected, user:, email: "me@example.com") }
  let(:calendar) { create(:calendar, google_account: account, google_id: "me@example.com", default_reminders: [ 10 ]) }
  let!(:event) do
    create(:event, calendar:, google_id: "inv", title: "Planning", location: "Rua Augusta 1", description: "See https://example.com/doc",
      meet_url: "https://meet.google.com/abc", mine: false, response_status: "needsAction", organizer_name: "Ana",
      attendees: [ { "email" => "me@example.com", "self" => true, "responseStatus" => "needsAction" }, { "email" => "ana@client.com", "displayName" => "Ana", "organizer" => true, "responseStatus" => "accepted" } ])
  end

  before { sign_in_as(user) }

  it "shows when, where, the Meet link, notes and who's coming" do
    get event_path("inv")
    expect(response.body).to include("Planning", "Wednesday 2 December, 11:00–12:00", "Rua Augusta 1", "Join Google Meet",
      'href="https://example.com/doc"', "Ana invited you", "10 min before", "hasn&#39;t answered")
  end

  it "marks each guest's answer on their avatar, and counts them" do
    get event_path("inv")
    expect(response.body).to include("1 going · 1 hasn&#39;t answered", "reply-badge reply-badge--accepted")
    expect(response.body).not_to include("reply-badge--needsAction")
  end

  it "answers the invitation in Google" do
    patched = stub_google(:patch, "/calendars/me%40example.com/events/inv")
    patch event_reply_path("inv"), params: { answer: "accepted" }
    expect(patched).to have_been_requested
    expect(event.reload).to have_attributes(response_status: "accepted", transparent: false)
    follow_redirect!
    expect(response.body).to include("You&#39;re going.")
  end

  it "sends him back to the week when the event is gone" do
    get event_path("nope")
    expect(response).to redirect_to(root_path)
  end
end
