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
end
