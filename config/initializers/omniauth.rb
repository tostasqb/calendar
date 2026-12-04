# Signing in and connecting each further Google account are the same OAuth
# flow. offline + consent: Google only hands out a refresh token on consent,
# and the app needs one per account to sync while nobody is looking.
#
# Scopes: calendar.readonly reads the calendar list, events and freeBusy;
# calendar.events writes the bookings; contacts.readonly reads his saved
# contacts (to invite them). Nothing else of the account.
Rails.application.config.middleware.use OmniAuth::Builder do
  provider :google_oauth2, ENV["GOOGLE_CLIENT_ID"], ENV["GOOGLE_CLIENT_SECRET"],
    scope: "email,profile,https://www.googleapis.com/auth/calendar.readonly,https://www.googleapis.com/auth/calendar.events,https://www.googleapis.com/auth/contacts.readonly",
    access_type: "offline",
    prompt: "consent select_account",
    include_granted_scopes: true
end

# POST only, with Rails' CSRF token (omniauth-rails_csrf_protection).
OmniAuth.config.allowed_request_methods = %i[post]
OmniAuth.config.on_failure = ->(env) { OmniAuth::FailureEndpoint.new(env).redirect_to_failure }
