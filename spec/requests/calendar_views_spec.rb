require "rails_helper"

# Spec time: Tue 1 Dec 2026, 10:00 Lisbon.
RSpec.describe "Today, Day, Week and Month" do
  let(:user) { create(:user) }
  let(:account) { create(:google_account, user:, email: "me@example.com") }
  let(:calendar) { create(:calendar, google_account: account, name: "Business") }

  before { sign_in_as(user) }

  it "shows what's next, what needs an answer, and the rest of today; swipes to the days beside it" do
    create(:event, calendar:, title: "Intro call", starts_at: Time.zone.local(2026, 12, 1, 10, 30), ends_at: Time.zone.local(2026, 12, 1, 11), meet_url: "https://meet.google.com/x")
    create(:event, calendar:, title: "Pickup", starts_at: Time.zone.local(2026, 12, 1, 17, 30), ends_at: Time.zone.local(2026, 12, 1, 18))
    create(:event, calendar:, google_id: "inv", title: "Planning", mine: false, response_status: "needsAction", organizer_name: "Ana",
      starts_at: Time.zone.local(2026, 12, 4, 10), ends_at: Time.zone.local(2026, 12, 4, 11))
    get today_path
    expect(response.body).to include("Next · in 30 min", "Intro call", "Join Meet", "Needs your answer", "Planning", "Pickup", "Tomorrow · Wed 2 Dec")
    expect(response.body).to include(%(data-swipe-prev-value="/day/2026-11-30"), %(data-swipe-next-value="/day/2026-12-02"))
  end

  it "shows another day the way Today does, and a month with the chosen day's events" do
    create(:event, calendar:, title: "Dentist", starts_at: Time.zone.local(2026, 12, 3, 15), ends_at: Time.zone.local(2026, 12, 3, 16))
    create(:event, calendar:, title: "Planning", mine: false, response_status: "needsAction", organizer_name: "Ana",
      starts_at: Time.zone.local(2026, 12, 3, 11), ends_at: Time.zone.local(2026, 12, 3, 12))
    get day_path("2026-12-03")
    expect(response.body).to include("Thu 3 December", "Dentist", %(class="agenda__item is-pending"), "Ana invited you · not answered",
      %(data-swipe-next-value="/day/2026-12-04"))
    expect(response.body.index("Planning")).to be < response.body.index("Dentist")
    get month_path("2026-12", day: "2026-12-03")
    expect(response.body).to include("December 2026", "Thursday 3 December", "Dentist", %(data-swipe-prev-value="/month/2026-11"))
  end

  it "lands on Today when a day is today, and swipes from yesterday into Today" do
    get day_path("2026-12-01")
    expect(response).to redirect_to(today_path)
    get day_path("2026-11-30")
    expect(response.body).to include(%(data-swipe-next-value="/today"))
  end

  it "shows the week with its strip and swipes to the weeks beside it" do
    get week_path("2026-11-30")
    expect(response.body).to include("30 Nov – 6 Dec 2026", %(class="strip"), %(data-swipe-next-value="/week/2026-12-07"))
  end
end
