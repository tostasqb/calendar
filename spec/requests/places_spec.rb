require "rails_helper"

RSpec.describe "Place suggestions for Where" do
  let(:user) { create(:user) }
  let(:account) { create(:google_account, user:) }
  let!(:calendar) { create(:calendar, google_account: account) }

  before do
    sign_in_as(user)
    create(:event, calendar:, location: "Casa do Alentejo, Lisboa")
  end

  it "offers places he's used before, then Google's, saying where they come from" do
    stub_const("ENV", ENV.to_h.merge("GOOGLE_MAPS_API_KEY" => "key"))
    google = stub_request(:post, GooglePlaces::URL).with(headers: { "X-Goog-Api-Key" => "key" }, body: hash_including("input" => "casa", "sessionToken" => "abcdefgh12"))
      .to_return(status: 200, headers: { "Content-Type" => "application/json" }, body: { suggestions: [
        { placePrediction: { text: { text: "Casa da Música, Porto, Portugal" }, structuredFormat: { mainText: { text: "Casa da Música" }, secondaryText: { text: "Porto, Portugal" } } } }
      ] }.to_json)
    get places_suggest_path(q: "casa", session: "abcdefgh12")
    expect(google).to have_been_requested
    expect(response.parsed_body).to eq([
      { "text" => "Casa do Alentejo, Lisboa", "main" => "Casa do Alentejo, Lisboa", "secondary" => "Used before", "used" => true },
      { "text" => "Casa da Música, Porto, Portugal", "main" => "Casa da Música", "secondary" => "Porto, Portugal" }
    ])
  end

  it "without a Maps key, still offers his own places and never calls Google" do
    stub_const("ENV", ENV.to_h.except("GOOGLE_MAPS_API_KEY"))
    get places_suggest_path(q: "alentejo")
    expect(response.parsed_body.map { it["text"] }).to eq([ "Casa do Alentejo, Lisboa" ])
  end
end
