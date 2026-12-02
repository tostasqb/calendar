source "https://rubygems.org"

ruby "4.0.5"

gem "rails", "8.1.3"
gem "propshaft"
gem "pg", "~> 1.5"
gem "puma", ">= 7.0"
gem "bootsnap", require: false

# json 3.0 dropped the positional options hash ActiveSupport 8.1.3 still
# passes to JSON.parse.
gem "json", "~> 2.20"

# Hotwire via importmap, no Node.
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"

# Jobs in Postgres, run inside Puma: calendar sync every few minutes.
gem "solid_queue", "~> 1.2"

# Secrets from a git-ignored .env, never Rails credentials.
gem "dotenv-rails"

# Sign in with Google, and connecting each further Google account, are the
# same OAuth dance. The CSRF gem makes the request phase POST-only.
gem "omniauth-google-oauth2", "~> 1.2"
gem "omniauth-rails_csrf_protection", "~> 1.0"

# The Google Calendar REST API is a handful of JSON calls; Faraday keeps them
# plain and easy to stub (WebMock) rather than pulling in google-apis-*.
gem "faraday", "~> 2.12"

# The guest's "Add to Apple / Outlook" .ics.
gem "icalendar", "~> 2.12"

# Notifications on his phone: Web Push with VAPID keys from ENV (PushKeys).
gem "web-push", "~> 3.1"

# Errors in production go to Sentry (SENTRY_DSN_KEY in .env; nothing sent without it).
gem "sentry-ruby", "~> 7.3"
gem "sentry-rails", "~> 7.3"

gem "rails-i18n", "~> 8.0"
gem "tzinfo-data", platforms: %i[ windows jruby ]

group :development, :test do
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "brakeman", require: false
  gem "rspec-rails", "~> 8.0"
  gem "factory_bot_rails"
  gem "rubocop-rails-omakase", "~> 1.1", require: false
end

group :development do
  gem "web-console"
  # Deploy: plain Capistrano + rails (assets/migrations) + rbenv.
  # Puma is a host systemd service restarted by a sudo task
  # (lib/capistrano/tasks/calendar.rake); provisioning is Ansible (deploy/ansible).
  gem "capistrano", "~> 3.19", require: false
  gem "capistrano-rails", "~> 1.7", require: false
  gem "capistrano-rbenv", "~> 2.2", require: false
end

group :test do
  gem "capybara"
  gem "cuprite"
  gem "webmock"
end
