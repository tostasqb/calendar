require "rails_helper"

RSpec.describe Booker do
  let(:user) { create(:user) }
  let(:start) { Time.zone.local(2026, 12, 2, 15) }

  context "with a demo account (no Google)" do
    let(:calendar) { create(:calendar, google_account: create(:google_account, user:)) }
    let(:link) { create(:booking_link, user:, calendar:) }

    it "books an offered time and mirrors it on the week" do
      described_class.new(link).book(starts_at: start, name: "Marta", email: "marta@example.com", time_zone: "Europe/Madrid")

      expect(link.reload).to have_attributes(status: "booked", starts_at: start, ends_at: start + 30.minutes, guest_name: "Marta", guest_time_zone: "Europe/Madrid")
      expect(calendar.events.sole).to have_attributes(booking_link: link, starts_at: start)
    end

    it "refuses a time that isn't offered" do
      expect { described_class.new(link).book(starts_at: start + 10.minutes, name: "M", email: "m@example.com") }.to raise_error(Booker::Taken)
      expect { described_class.new(link).book(starts_at: Time.zone.local(2026, 12, 20, 15), name: "M", email: "m@example.com") }.to raise_error(Booker::Taken)
    end

    it "moves a booking, freeing its old time" do
      described_class.new(link).book(starts_at: start, name: "Marta", email: "marta@example.com")
      described_class.new(link).reschedule(starts_at: start + 30.minutes)

      expect(link.reload.starts_at).to eq(start + 30.minutes)
      expect(calendar.events.sole.starts_at).to eq(start + 30.minutes)
    end
  end

  context "with a connected Google account" do
    let(:account) { create(:google_account, :connected, user:) }
    let(:calendar) { create(:calendar, google_account: account, google_id: "work@example.com") }
    let(:link) { create(:booking_link, user:, calendar:, notes: "Bring the sitemap.") }

    it "writes the event with the guest and a Meet, after freeBusy agrees" do
      stub_free_busy
      insert = stub_google(:post, "/calendars/work%40example.com/events", query: { "conferenceDataVersion" => "1", "sendUpdates" => "all" },
        body: { "id" => "g1", "hangoutLink" => "https://meet.google.com/abc", "htmlLink" => "https://g/g1" })

      described_class.new(link).book(starts_at: start, name: "Marta", email: "marta@example.com", message: "Hi!")

      expect(insert.with { |req|
        body = JSON.parse(req.body)
        body["attendees"] == [ { "email" => "marta@example.com", "displayName" => "Marta" } ] &&
          body.dig("conferenceData", "createRequest", "conferenceSolutionKey", "type") == "hangoutsMeet" &&
          body.dig("extendedProperties", "private", "bookingLinkId") == link.id.to_s &&
          body["description"].include?("Bring the sitemap.") && body["description"].include?("Marta: Hi!")
      }).to have_been_made
      expect(link.reload).to have_attributes(google_event_id: "g1", meet_url: "https://meet.google.com/abc")
      expect(calendar.events.sole.google_id).to eq("g1")
    end

    it "invites whoever the guest brings along" do
      stub_free_busy
      insert = stub_google(:post, "/calendars/work%40example.com/events", query: { "conferenceDataVersion" => "1", "sendUpdates" => "all" },
        body: { "id" => "g1" })

      described_class.new(link).book(starts_at: start, name: "Marta", email: "marta@example.com", message: "Just for you",
        others: [ { "name" => "Rui", "email" => "rui@example.com" }, { "name" => "", "email" => "ana@example.com" } ])

      expect(insert.with { |req|
        body = JSON.parse(req.body)
        body["attendees"] == [ { "email" => "marta@example.com", "displayName" => "Marta" },
          { "email" => "rui@example.com", "displayName" => "Rui" }, { "email" => "ana@example.com" } ] &&
          # They all read it: her note to him and her link (which cancels) stay out.
          body["description"] == "Bring the sitemap."
      }).to have_been_made
      expect(link.reload.other_names).to eq(%w[Rui ana@example.com])
    end

    it "refuses when Google already has something there the mirror doesn't know yet" do
      stub_free_busy([ [ start, start + 1.hour ] ])
      expect { described_class.new(link).book(starts_at: start, name: "M", email: "m@example.com") }.to raise_error(Booker::Taken)
      expect(link.reload).to be_open
    end

    it "doesn't let whole-day busy blocks from freeBusy close a slot (that's the calendar's switch)" do
      day = Time.zone.local(2026, 12, 2)
      stub_free_busy([ [ day, day + 1.day ] ])
      stub_google(:post, "/calendars/work%40example.com/events", body: { "id" => "g1" })
      expect { described_class.new(link).book(starts_at: start, name: "M", email: "m@example.com") }.not_to raise_error
    end

    it "fails without booking when Google errors" do
      stub_free_busy
      stub_google(:post, "/calendars/work%40example.com/events", status: 500, body: { "error" => { "message" => "boom" } })
      expect { described_class.new(link).book(starts_at: start, name: "M", email: "m@example.com") }.to raise_error(Booker::Failed)
      expect(link.reload).to be_open
    end

    it "cancels in Google too" do
      link.update!(status: "booked", starts_at: start, ends_at: start + 30.minutes, google_event_id: "g1")
      delete = stub_request(:delete, "#{GoogleStubs::API}/calendars/work%40example.com/events/g1?sendUpdates=all").to_return(status: 204)

      described_class.new(link).cancel

      expect(delete).to have_been_made
      expect(link.reload).to be_cancelled
    end
  end
end
