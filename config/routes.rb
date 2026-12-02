# the owner's app at /, the guest's invite at /b/<token>.
Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "weeks#show"
  # The installable app (Rails' PWA controller renders app/views/pwa/*).
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  get "e/:google_id", to: "events#show", as: :event, constraints: { google_id: %r{[^/]+} }
  patch "e/:google_id/reply", to: "events#reply", as: :event_reply, constraints: { google_id: %r{[^/]+} }
  get "alerts", to: "alerts#index"
  post "alerts/read", to: "alerts#read", as: :read_alerts

  get "privacy", to: "pages#privacy"
  get "terms", to: "pages#terms"
  get "week/:date", to: "weeks#show", as: :week, constraints: { date: /\d{4}-\d{2}-\d{2}/ }
  post "week/open", to: "weeks#toggle_open", as: :toggle_open

  get "sign_in", to: "sessions#new"
  delete "sign_out", to: "sessions#destroy"
  post "dev/sign_in", to: "sessions#dev", as: :dev_sign_in if Rails.env.development?

  # POST /auth/google_oauth2 (OmniAuth middleware) starts the dance.
  get "auth/google_oauth2/callback", to: "google_accounts#create"
  get "auth/failure", to: "google_accounts#failure"

  resources :links, controller: "booking_links", param: :token, only: %i[index new create show destroy]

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
    get "hours", to: "hours#edit", as: :hours
    patch "hours", to: "hours#update"
  end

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
