require "rails_helper"

# Spec time: Tue 1 Dec 2026, 10:00 Lisbon.
RSpec.describe "The Calendar tab: Day, 3 days, Week, Month" do
  let(:user) { create(:user) }
  let(:account) { create(:google_account, user:, email: "me@example.com") }
  let(:calendar) { create(:calendar, google_account: account, name: "Business") }

  before { sign_in_as(user) }

  it "opens the view used last on this device, a phone's first time on today's Day, a desk's on this week" do
    get calendar_path(first: "day")
    expect(response).to redirect_to(day_path("2026-12-01"))
    get calendar_path
    expect(response).to redirect_to(week_path("2026-11-30"))
    get three_days_path("2026-12-01")
    get calendar_path
    expect(response).to redirect_to(three_days_path("2026-12-01"))
    get "/today"
    expect(response).to redirect_to("/calendar?first=day")
  end

  it "shows today's Day on the hour grid, the next event standing out, and swipes to the days beside it" do
    create(:event, calendar:, title: "Daily", starts_at: Time.zone.local(2026, 12, 1, 9, 30), ends_at: Time.zone.local(2026, 12, 1, 9, 45))
    create(:event, calendar:, title: "Intro call", starts_at: Time.zone.local(2026, 12, 1, 10, 30), ends_at: Time.zone.local(2026, 12, 1, 11),
      meet_url: "https://meet.google.com/x")
    create(:event, calendar:, title: "Planning", mine: false, response_status: "needsAction",
      starts_at: Time.zone.local(2026, 12, 1, 15), ends_at: Time.zone.local(2026, 12, 1, 16))
    get day_path("2026-12-01")
    expect(response.body).to include("Tue 1 December", "Next · in 30 min", "Join Meet", %(data-swipe-next-value="/day/2026-12-02"))
    expect(response.body).to match(/class="block block--event[^"]*is-past[^"]*"[^>]*title="Daily/)
    expect(response.body).to match(/is-pending[^>]*title="Planning · 15:00–16:00 · Business · not answered"/)
  end

  it "shows three days side by side and swipes by three" do
    create(:event, calendar:, title: "Dentist", starts_at: Time.zone.local(2026, 12, 3, 15), ends_at: Time.zone.local(2026, 12, 3, 16))
    get three_days_path("2026-12-02")
    expect(response.body).to include("2 – 4 December", "Dentist", %(data-swipe-next-value="/3days/2026-12-05"), %(data-swipe-prev-value="/3days/2026-11-29"))
  end

  it "shows the week as the desk's planner and the phone's list, and swipes to the weeks beside it" do
    create(:event, calendar:, title: "Dentist", starts_at: Time.zone.local(2026, 12, 3, 15), ends_at: Time.zone.local(2026, 12, 3, 16))
    get week_path("2026-11-30")
    expect(response.body).to include("30 Nov – 6 Dec", %(class="planner"), %(id="quick"), %(href="#day-2026-12-03"), %(id="day-2026-12-03"),
      %(data-swipe-next-value="/week/2026-12-07"))
    expect(response.body).to include("week__col--today", "week__allday-cell--today")

    # Earlier in the week: over, so faded like today's past ones.
    create(:event, calendar:, title: "Gym", starts_at: Time.zone.local(2026, 11, 30, 8), ends_at: Time.zone.local(2026, 11, 30, 9))
    create(:event, calendar:, title: "Holiday", all_day: true, starts_at: Time.zone.local(2026, 11, 30), ends_at: Time.zone.local(2026, 12, 1))
    get week_path("2026-11-30")
    expect(response.body).to match(/class="block block--event[^"]*is-past[^"]*"[^>]*title="Gym/)
    expect(response.body).to match(/class="allday [^"]*is-past"[^>]*>Holiday/)
    expect(response.body).not_to match(/is-past[^"]*"[^>]*title="Dentist/)
  end

  it "opens an event in the desk's card when asked to" do
    create(:event, calendar:, google_id: "abc", title: "Dentist", starts_at: Time.zone.local(2026, 12, 3, 15), ends_at: Time.zone.local(2026, 12, 3, 16))
    get week_path("2026-11-30", e: "abc")
    expect(response.body).to include(%(data-planner-open-value="/e/abc"))
  end

  it "shows a month with the chosen day's events" do
    create(:event, calendar:, title: "Dentist", starts_at: Time.zone.local(2026, 12, 3, 15), ends_at: Time.zone.local(2026, 12, 3, 16))
    get month_path("2026-12", day: "2026-12-03")
    expect(response.body).to include("December 2026", "Thursday 3 December", "Dentist", %(data-swipe-prev-value="/month/2026-11"))
  end

  it "lets a desk open a Month event in the side panel, and a day's week from its number" do
    create(:event, calendar:, google_id: "dent", title: "Dentist", starts_at: Time.zone.local(2026, 12, 3, 15), ends_at: Time.zone.local(2026, 12, 3, 16))
    get month_path("2026-12")
    expect(response.body).to include(%(data-desk-href="/week/2026-11-30"), %(href="/e/dent"))
    expect(response.body).to match(/class="month__title[^"]*"[^>]*data-panel="true"/)
  end
end
