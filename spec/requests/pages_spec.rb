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

  it "sends a Content-Security-Policy that only runs the app's own scripts" do
    get privacy_path
    csp = response.headers["Content-Security-Policy"]
    expect(csp).to include("script-src 'self' 'nonce-", "frame-ancestors 'self'", "object-src 'none'", "form-action 'self' https://accounts.google.com")
    nonce = csp[/'nonce-([^']+)'/, 1]
    expect(response.body).to include(%(nonce="#{nonce}"))
  end

  it "never shows back text from the address on a failed Google sign-in" do
    get "/auth/failure", params: { message: "<b>Call 555</b>", strategy: "google_oauth2" }
    follow_redirect!
    expect(response.body).to include("Google didn&#39;t connect: something went wrong.")
    expect(response.body).not_to include("Call 555")
  end
end
