require "rails_helper"

RSpec.describe "Hugo's side" do
  around { |example| with_owner_emails { example.run } }

  def with_owner_emails
    previous = ENV["OWNER_EMAILS"]
    ENV["OWNER_EMAILS"] = "hugo@example.com"
    yield
  ensure
    ENV["OWNER_EMAILS"] = previous
  end

  before { allow(SyncAccountJob).to receive(:perform_later) }

  it "sends strangers to sign in" do
    get week_path("2026-11-30")
    expect(response).to redirect_to(sign_in_path)
  end

  it "signs in the owner with Google, creating him and his account" do
    google_auth(email: "hugo@example.com")
    get "/auth/google_oauth2/callback"

    user = User.sole
    expect(user).to have_attributes(email: "hugo@example.com", name: "Hugo Bento")
    expect(user.google_accounts.sole.refresh_token).to eq("refresh-hugo@example.com")
    expect(SyncAccountJob).to have_received(:perform_later)
    expect(response).to redirect_to(root_path)
  end

  it "refuses anyone else" do
    google_auth(email: "someone@example.com")
    get "/auth/google_oauth2/callback"
    expect(User.count).to eq(0)
    expect(response).to redirect_to(sign_in_path)
  end

  context "signed in" do
    let(:user) { create(:user, email: "hugo@example.com") }
    let!(:account) { create(:google_account, user:, email: "hugo@example.com") }
    let!(:calendar) { create(:calendar, google_account: account) }

    before { sign_in_as(user) }

    it "connects another Google account to the same owner" do
      google_auth(email: "personal@example.com", refresh_token: "r2")
      get "/auth/google_oauth2/callback"
      expect(user.google_accounts.pluck(:email)).to contain_exactly("hugo@example.com", "personal@example.com")
      expect(response).to redirect_to(settings_calendars_path)
    end

    it "shows the week" do
      create(:event, calendar:, title: "Accountant")
      get week_path("2026-11-30")
      expect(response.body).to include("Accountant", "30 Nov – 6 Dec")
      # Switches save by reloading the page: morph it, keep the scroll.
      expect(response.body).to include(%(name="turbo-refresh-method" content="morph"), %(name="turbo-refresh-scroll" content="preserve"))
    end

    it "shows an event once when two connected calendars both hold it" do
      shared = create(:calendar, google_account: create(:google_account, user:), google_id: calendar.google_id, access_role: "reader")
      create(:event, calendar:, google_id: "same", title: "Dentist")
      create(:event, calendar: shared, google_id: "same", title: "Dentist")
      get week_path("2026-11-30")
      expect(response.body.scan(%(<span class="block__title">Dentist</span>)).size).to eq(1)
    end

    it "makes a booking link" do
      post links_path, params: { booking_link: { title: "Kick-off: Lumen", duration_minutes: 45, guest_email: "marta@example.com",
        opens_on: "2026-12-01", closes_on: "2026-12-15", meet: "1", calendar_id: calendar.id } }
      link = user.booking_links.sole
      expect(link).to have_attributes(title: "Kick-off: Lumen", duration_minutes: 45, calendar:)
      follow_redirect!
      expect(response.body).to include(guest_booking_url(link))
    end

    it "edits a link before anyone books it, not after" do
      link = create(:booking_link, user:, title: "Kick-off")
      patch link_path(link), params: { booking_link: { title: "Kick-off · Lumen", duration_minutes: 45 } }
      expect(link.reload).to have_attributes(title: "Kick-off · Lumen", duration_minutes: 45)
      link.update!(status: "booked", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 45.minutes)
      get edit_link_path(link)
      expect(response).to redirect_to(link_path(link))
    end

    it "keeps a booked link's address, and opens the calendar on its call" do
      starts = Time.zone.local(2026, 12, 9, 13)
      link = create(:booking_link, user:, title: "Kick-off", status: "booked", starts_at: starts, ends_at: starts + 30.minutes, guest_name: "Alain", guest_email: "alain@example.com")
      create(:event, calendar:, google_id: "booked1", booking_link: link, starts_at: starts, ends_at: starts + 30.minutes)
      get link_path(link)
      expect(response.body).to include(guest_booking_url(link), "See it in the calendar", calendar_path(date: "2026-12-09", e: "booked1").gsub("&", "&amp;"))
      get calendar_path(date: "2026-12-09", e: "booked1")
      expect(response).to redirect_to(week_path("2026-12-07", e: "booked1"))
      cookies[:cal_view] = "day"
      get calendar_path(date: "2026-12-09", e: "booked1")
      expect(response).to redirect_to(day_path("2026-12-09", e: "booked1"))
    end

    it "saves his profile, and new links start from it" do
      patch settings_profile_path, params: { user: { name: "Hugo B.", time_zone: "Lisbon", second_time_zone: "", link_minutes: 45, link_window_days: 7, link_meet: "0" } }
      expect(user.reload).to have_attributes(name: "Hugo B.", second_time_zone: nil, link_minutes: 45, link_window_days: 7, link_meet: false)
      get new_link_path
      expect(response.body).to include(%(value="45" checked="checked"), %(value="2026-12-08"))
    end

    it "edits an older link without the browser refusing its start date, and re-syncs on a new time zone" do
      link = create(:booking_link, user:, opens_on: Date.current - 3, closes_on: Date.current + 10)
      get edit_link_path(link)
      expect(response.body).not_to include(%(min="#{Date.current.iso8601}"))
      calendar.update!(sync_token: "kept")
      patch settings_profile_path, params: { user: { time_zone: "Madrid", link_minutes: 30, link_window_days: 14 } }
      expect(calendar.reload.sync_token).to be_nil
    end

    it "flips a calendar's switches" do
      patch settings_calendar_path(calendar), params: { calendar: { blocks: "0", notify: "0" } }
      expect(calendar.reload).to have_attributes(blocks: false, notify: false)

      patch settings_calendar_path(calendar), params: { calendar: { custom_color: "#1B7F5A" } }
      expect(calendar.reload.display_color).to eq("#1b7f5a")
      patch settings_calendar_path(calendar), params: { calendar: { custom_color: "" } }
      expect(calendar.reload).to have_attributes(custom_color: nil, display_color: calendar.color)
    end

    it "saves hours typed as text, and refuses nonsense" do
      patch settings_hours_path, params: { user: { buffer_minutes: 15, max_per_day: 4, min_notice_minutes: 60 }, hours: { "1" => "09:00-13:00, 14:00-17:00", "3" => "" } }
      expect(user.reload.working_hours).to eq("1" => [ [ 540, 780 ], [ 840, 1020 ] ])

      patch settings_hours_path, params: { user: { buffer_minutes: 15 }, hours: { "2" => "lunchtime" } }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
