require "rails_helper"

# Repeats as Google Calendar offers them, and the RRULE each one sends.
RSpec.describe EventForm, "repeats" do
  let(:user) { create(:user) }

  def form(date: Date.new(2026, 12, 3), **attrs) = described_class.new(user:, date:, start: "10:00", minutes: 30, **attrs)

  it "words the rhythms for the event's date" do
    expect(form.repeat_options.keys).to eq([ "Doesn't repeat", "Every day", "Every week on Thursday", "Every month on the first Thursday",
      "Every year on 3 December", "Every weekday (Monday to Friday)", "Custom…" ])
    expect(form(date: Date.new(2026, 12, 31)).repeat_options.keys).to include("Every month on the last Thursday")
  end

  it "turns each rhythm into Google's rule" do
    expect(form(repeat: "DAILY").rrule).to eq("RRULE:FREQ=DAILY")
    expect(form(repeat: "WEEKDAYS").rrule).to eq("RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR")
    expect(form(repeat: "MONTHLY_NTH").rrule).to eq("RRULE:FREQ=MONTHLY;BYDAY=1TH")
    expect(form(repeat: "MONTHLY_NTH", date: Date.new(2026, 12, 31)).rrule).to eq("RRULE:FREQ=MONTHLY;BYDAY=-1TH")
    expect(form(repeat: "YEARLY").rrule).to eq("RRULE:FREQ=YEARLY")
  end

  it "builds a custom rhythm: every N weeks on chosen days, months on the weekday" do
    expect(form(repeat: "CUSTOM", repeat_freq: "WEEKLY", repeat_interval: 2, repeat_days: %w[TH MO]).rrule).to eq("RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,TH")
    expect(form(repeat: "CUSTOM", repeat_freq: "WEEKLY").rrule).to eq("RRULE:FREQ=WEEKLY;BYDAY=TH")
    expect(form(repeat: "CUSTOM", repeat_freq: "MONTHLY", repeat_monthly: "nth", repeat_interval: 3).rrule).to eq("RRULE:FREQ=MONTHLY;INTERVAL=3;BYDAY=1TH")
    expect(form(repeat: "CUSTOM", repeat_freq: "MONTHLY").rrule).to eq("RRULE:FREQ=MONTHLY")
  end

  it "ends never, on a date or after so many times" do
    expect(form(repeat: "DAILY", repeat_end: "never", repeat_until: Date.new(2027, 1, 1)).rrule).to eq("RRULE:FREQ=DAILY")
    expect(form(repeat: "DAILY", repeat_end: "on", repeat_until: Date.new(2027, 1, 1)).rrule).to eq("RRULE:FREQ=DAILY;UNTIL=20270101T235959Z")
    expect(form(repeat: "DAILY", repeat_end: "after", repeat_count: 10).rrule).to eq("RRULE:FREQ=DAILY;COUNT=10")
  end

  it "refuses what Google wouldn't take" do
    calendar = create(:calendar, google_account: create(:google_account, user:))
    bad = form(calendar_id: calendar.id, title: "x", client_id: described_class.new_client_id, repeat: "CUSTOM", repeat_interval: 0, repeat_days: %w[XX], repeat_end: "after")
    expect(bad).not_to be_valid
    expect(bad.errors.attribute_names).to include(:repeat_interval, :repeat_days, :repeat_count)
  end
end
