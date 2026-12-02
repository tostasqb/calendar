require "rails_helper"

RSpec.describe ReminderJob do
  let(:user) { create(:user) }
  let(:calendar) { create(:calendar, google_account: create(:google_account, user:), default_reminders: [ 10 ]) }

  it "reminds at the calendar's default, once" do
    create(:event, calendar:, title: "Accountant", starts_at: 8.minutes.from_now, ends_at: 1.hour.from_now)
    2.times { described_class.perform_now }
    expect(user.alerts.sole).to have_attributes(kind: "reminder", title: "Accountant at 10:08", body: "In 10 min · Business")
  end

  it "gives all-day events no timed defaults, only their own reminders" do
    create(:event, calendar:, title: "Holiday", all_day: true, starts_at: Time.zone.local(2026, 12, 1, 10, 5), ends_at: Time.zone.local(2026, 12, 2))
    described_class.perform_now
    expect(user.alerts).to be_empty
  end

  it "uses the event's own minutes, and skips what's declined, not due yet, or long missed" do
    create(:event, calendar:, title: "Own", reminders: [ 60 ], starts_at: 59.minutes.from_now, ends_at: 2.hours.from_now)
    create(:event, calendar:, title: "Declined", response_status: "declined", starts_at: 5.minutes.from_now, ends_at: 1.hour.from_now)
    create(:event, calendar:, title: "Later", starts_at: 3.hours.from_now, ends_at: 4.hours.from_now)
    create(:event, calendar:, title: "Missed", reminders: [ 30 ], starts_at: 20.minutes.from_now, ends_at: 1.hour.from_now)
    described_class.perform_now
    expect(user.alerts.pluck(:title)).to eq([ "Own at 10:59" ])
  end
end
