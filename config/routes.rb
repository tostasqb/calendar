# the owner's app at /, the guest's invite at /b/<token>.
Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "calendar#show"
  # The Calendar tab: the view used last on this device (Day · 3 days · Week · Month).
  get "calendar", to: "calendar#show"
  # The installable app (Rails' PWA controller renders app/views/pwa/*).
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  get "events/new", to: "events#new", as: :new_event
  get "events/context", to: "events#context", as: :event_context
  post "events", to: "events#create", as: :events
  scope "e/:google_id", controller: "events", constraints: { google_id: %r{[^/]+} } do
    get "", action: :show, as: :event
    get "edit", action: :edit, as: :edit_event
    patch "", action: :update
    delete "", action: :destroy
    patch "reply", action: :reply, as: :event_reply
  end
  get "search", to: "search#index"
  # People: his saved contacts and everyone he's met. An address may hold dots.
  get "people/suggest", to: "people#suggest", as: :people_suggest
  get "places/suggest", to: "places#suggest", as: :places_suggest
  get "people/:email", to: "people#show", as: :person, constraints: { email: %r{[^/]+} }, format: false
  get "alerts", to: "alerts#index"

  get "privacy", to: "pages#privacy"
  get "terms", to: "pages#terms"
  get "today", to: redirect("/calendar?first=day")
  get "3days/:date", to: "three_days#show", as: :three_days, constraints: { date: /\d{4}-\d{2}-\d{2}/ }
  get "day/:date", to: "days#show", as: :day, constraints: { date: /\d{4}-\d{2}-\d{2}/ }
  get "week/:date", to: "weeks#show", as: :week, constraints: { date: /\d{4}-\d{2}-\d{2}/ }
  get "month/:month", to: "months#show", as: :month, constraints: { month: /\d{4}-\d{2}/ }
  post "week/open", to: "weeks#toggle_open", as: :toggle_open

  get "sign_in", to: "sessions#new"
  delete "sign_out", to: "sessions#destroy"
  post "dev/sign_in", to: "sessions#dev", as: :dev_sign_in if Rails.env.development?

  # POST /auth/google_oauth2 (OmniAuth middleware) starts the dance.
  get "auth/google_oauth2/callback", to: "google_accounts#create"
  get "auth/failure", to: "google_accounts#failure"

  resources :links, controller: "booking_links", param: :token, only: %i[index new create show edit update destroy]

  get "settings", to: "settings/home#show"
  scope "settings", module: "settings", as: "settings" do
    get "calendars", to: "calendars#index", as: :calendars
    patch "calendars/:id", to: "calendars#update", as: :calendar
    patch "booking_calendar", to: "calendars#target", as: :booking_calendar
    post "accounts/:id/sync", to: "accounts#sync", as: :sync_account
    delete "accounts/:id", to: "accounts#destroy", as: :account
    get "notifications", to: "notifications#edit", as: :notifications
    patch "notifications", to: "notifications#update"
    post "notifications/test", to: "notifications#test", as: :test_notification
    resource :push_subscription, path: "notifications/device", only: %i[create destroy]
    get "profile", to: "profile#edit", as: :profile
    patch "profile", to: "profile#update"
    get "hours", to: "hours#edit", as: :hours
    patch "hours", to: "hours#update"
  end

  # The open page: his free times, read only (off unless he turns it on).
  get "open", to: "open#show"

  # The guest's side: no sign-in, the token is the credential.
  scope "b/:token", controller: "guest/bookings", constraints: { token: /[A-Za-z0-9]{24}/ } do
    get "", action: :show, as: :guest_booking
    post "", action: :create
    patch "", action: :update
    delete "", action: :destroy
    get "confirm", action: :confirm, as: :guest_booking_confirm
    get "change", action: :change, as: :guest_booking_change
    get "invite.ics", action: :ics, as: :guest_booking_ics
  end
end
