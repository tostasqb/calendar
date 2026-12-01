FactoryBot.define do
  factory :user do
    name { "Hugo Bento" }
    sequence(:email) { "owner#{it}@example.com" }
  end

  factory :google_account do
    user
    sequence(:email) { "account#{it}@example.com" }
    refresh_token { nil } # a demo account: never calls Google
    trait :connected do
      refresh_token { "refresh" }
      access_token { "access" }
      access_token_expires_at { 1.hour.from_now }
    end
  end

  factory :calendar do
    google_account
    sequence(:google_id) { "cal#{it}@group.calendar.google.com" }
    name { "Business" }
    color { "#2f5bd3" }
    access_role { "owner" }
  end

  factory :event do
    calendar
    sequence(:google_id) { "ev#{it}" }
    title { "Busy" }
    starts_at { Time.zone.local(2026, 12, 2, 11) }
    ends_at { starts_at + 1.hour }
  end

  factory :booking_link do
    user
    title { "Kick-off" }
    duration_minutes { 30 }
  end
end
