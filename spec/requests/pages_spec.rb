require "rails_helper"

RSpec.describe "Public pages" do
  it "serves privacy and terms without signing in" do
    create(:user, name: "Alex Demo")
    get privacy_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Alex Demo", "Limited Use")
    get terms_path
    expect(response).to have_http_status(:ok)
  end

  it "points to the owner's own site when CONTACT_URL is set" do
    create(:user, name: "Alex Demo")
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("CONTACT_URL").and_return("https://alex.example")
    get privacy_path
    expect(response.body).to include('href="https://alex.example"', "Talk with Alex")
    expect(response.body).not_to include("mailto:")
  end
end
