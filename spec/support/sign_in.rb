# Signs in through OmniAuth's test mode, the way Google would answer.
module SignInHelpers
  def google_auth(email:, name: "Hugo Bento", refresh_token: "refresh-#{email}")
    OmniAuth.config.test_mode = true
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: "google_oauth2", uid: email,
      info: { email:, name: },
      credentials: { token: "access", refresh_token:, expires_at: 1.hour.from_now.to_i }
    )
  end

  def sign_in_as(user)
    account = user.google_accounts.first || create(:google_account, user:)
    google_auth(email: account.email)
    allow(SyncAccountJob).to receive(:perform_later)
    get "/auth/google_oauth2/callback"
  end
end

RSpec.configure do |config|
  config.include SignInHelpers, type: :request
  config.after(type: :request) { OmniAuth.config.mock_auth[:google_oauth2] = nil }
end
