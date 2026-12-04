require "rails_helper"

RSpec.describe WeekLayout do
  let(:zone) { ActiveSupport::TimeZone["Europe/Lisbon"] }
  let(:days) { (Date.new(2026, 11, 30)..Date.new(2026, 12, 6)).to_a }
  let(:layout) { described_class.new(days:, events: [], zone:) }

  it "spans the whole day, so a late evening is on the grid" do
    expect(layout.hours).to eq(0...24)
    expect(layout.grid_minutes).to eq(24 * 60)
    expect(layout.span(days.first, zone.local(2026, 11, 30, 23), zone.local(2026, 12, 1, 0))).to have_attributes(top: 23 * 60, length: 60)
  end

  it "opens two hours before now on today's week, else in the morning" do
    expect(layout.opens_at(zone.local(2026, 12, 4, 9, 30))).to eq(7 * 60 + 30)
    expect(layout.opens_at(zone.local(2026, 12, 4, 1, 0))).to eq(0)
    expect(layout.opens_at(zone.local(2026, 12, 10, 21, 0))).to eq(7 * 60)
  end
end
