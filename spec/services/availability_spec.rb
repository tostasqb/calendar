require "rails_helper"

# Now is Tue 1 Dec 2026, 10:00 Lisbon (rails_helper). Default hours:
# Mon–Fri 10:00–12:30 and 15:00–18:00, 10 min buffer, 12 h notice, 3 a day.
RSpec.describe Availability do
  let(:user) { create(:user) }
  let(:account) { create(:google_account, user:) }
  let(:business) { create(:calendar, google_account: account) }
  let(:wednesday) { Date.new(2026, 12, 2) }

  def at(hour, minute = 0, day: wednesday) = Time.zone.local(day.year, day.month, day.day, hour, minute)
  def times(slots) = slots.map { it.strftime("%H:%M") }
  def slots(minutes = 30, day: wednesday) = times(described_class.new(user, day).slots_for(minutes))

  it "offers his hours on a 30-minute grid" do
    expect(slots).to eq(%w[10:00 10:30 11:00 11:30 12:00 15:00 15:30 16:00 16:30 17:00 17:30])
  end

  it "only offers starts where the whole call fits" do
    expect(slots(45)).to eq(%w[10:00 10:30 11:00 11:30 15:00 15:30 16:00 16:30 17:00])
  end

  it "offers nothing on a day without hours" do
    expect(slots(day: Date.new(2026, 12, 5))).to be_empty
  end

  it "keeps the buffer clear around a busy event" do
    create(:event, calendar: business, starts_at: at(11), ends_at: at(12))
    expect(slots.first(5)).to eq(%w[10:00 15:00 15:30 16:00 16:30])
  end

  it "ignores events marked Free, cancelled, or in calendars that don't block" do
    create(:event, calendar: business, starts_at: at(10), ends_at: at(12, 30), transparent: true)
    create(:event, calendar: business, starts_at: at(15), ends_at: at(18), status: "cancelled")
    quiet = create(:calendar, google_account: account, blocks: false)
    create(:event, calendar: quiet, starts_at: at(10), ends_at: at(18))
    expect(slots.size).to eq(11)
  end

  it "lets all-day events close the day only where the calendar says so" do
    holidays = create(:calendar, google_account: account, name: "Holidays", access_role: "reader")
    # Google marks holidays "Free"; the calendar's switch still decides.
    create(:event, calendar: holidays, all_day: true, transparent: true, starts_at: at(0), ends_at: at(0) + 1.day)
    expect(slots).not_to be_empty

    holidays.update!(all_day_blocks: true)
    expect(slots).to be_empty
  end

  it "respects the minimum notice" do
    user.update!(min_notice_minutes: 60)
    expect(slots(day: Date.new(2026, 12, 1))).to eq(%w[11:00 11:30 12:00 15:00 15:30 16:00 16:30 17:00 17:30])
  end

  it "treats a booked link as busy and stops at max_per_day" do
    create(:booking_link, user:, status: "booked", starts_at: at(10), ends_at: at(10, 30))
    expect(slots.first).to eq("11:00")

    user.update!(max_per_day: 1)
    expect(slots).to be_empty
  end

  it "doesn't count the booking being moved, nor its own Google event" do
    link = create(:booking_link, user:, status: "booked", starts_at: at(10), ends_at: at(10, 30))
    create(:event, calendar: business, booking_link: link, starts_at: at(10), ends_at: at(10, 30))
    expect(times(described_class.new(user, wednesday, ignoring: link).slots_for(30)).first).to eq("10:00")
  end

  it "builds times in his zone across a DST change" do
    user.update!(working_hours: { "0" => [ [ 600, 660 ] ] })
    sunday = Date.new(2027, 3, 28) # Lisbon springs forward at 01:00
    travel_to(Time.zone.local(2027, 3, 20))
    expect(described_class.new(user, sunday).slots_for(30).map { it.strftime("%H:%M %Z") }).to eq([ "10:00 WEST", "10:30 WEST" ])
  end

  it "draws free windows without the buffer around busy time" do
    create(:event, calendar: business, starts_at: at(11), ends_at: at(12))
    windows = described_class.new(user, wednesday).free_windows
    expect(windows.map { "#{it.starts_at.strftime("%H:%M")}-#{it.ends_at.strftime("%H:%M")}" }).to eq(%w[10:00-10:50 12:10-12:30 15:00-18:00])
  end
end
