require "rails_helper"

RSpec.describe "A guest's invite" do
  let(:user) { create(:user) }
  let(:calendar) { create(:calendar, google_account: create(:google_account, user:)) }
  let(:link) { create(:booking_link, user:, calendar:, title: "Kick-off", duration_minutes: 45, guest_name: "Marta", guest_email: "marta@example.com") }
  let(:slot) { Time.zone.local(2026, 12, 3, 16, 30) }

  it "shows what it's about, and times in the guest's zone with his beside them" do
    get guest_booking_path(link, day: "2026-12-03", tz: "Europe/Madrid")
    expect(response.body).to include("Kick-off", "45 min", "17:30", "16:30 for Hugo")
  end

  it "speaks the guest's language" do
    get guest_booking_path(link), headers: { "Accept-Language" => "es-ES,es;q=0.9" }
    expect(response.body).to include("Elige un día")
    get guest_booking_path(link, lang: "pt")
    expect(response.body).to include("Escolha um dia")
  end

  it "confirms with the name and email already filled in, then books" do
    get guest_booking_confirm_path(link, start: slot.iso8601)
    expect(response.body).to include('value="Marta"', 'value="marta@example.com"', "Confirm 45 min call")

    post guest_booking_path(link), params: { start: slot.iso8601, name: "Marta Ruiz", email: "marta@example.com" }
    expect(link.reload).to have_attributes(status: "booked", starts_at: slot, guest_name: "Marta Ruiz")
    follow_redirect!
    expect(response.body).to include("You&#39;re booked")
    expect(user.alerts.sole).to have_attributes(kind: "booked", title: "Marta Ruiz booked: Kick-off", body: "Thu 3 Dec, 16:30–17:15")
  end

  it "sends a stale or edited start back to the picker" do
    get guest_booking_confirm_path(link, start: Time.zone.local(2026, 12, 3, 16, 40).iso8601)
    expect(response).to redirect_to(guest_booking_path(link))
  end

  it "says so when the time was just taken" do
    allow_any_instance_of(Booker).to receive(:book).and_raise(Booker::Taken)
    post guest_booking_path(link), params: { start: slot.iso8601, name: "M", email: "m@example.com" }
    follow_redirect!
    expect(response.body).to include("That time was just taken")
  end

  it "asks again for a missing name" do
    post guest_booking_path(link), params: { start: slot.iso8601, name: "", email: "m@example.com" }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Your name and a valid email, please.")
    expect(link.reload).to be_open
  end

  it "lets the guest invite others: empty rows, repeats and their own address left out" do
    get guest_booking_confirm_path(link, start: slot.iso8601)
    expect(response.body).to include("Invite others", 'data-others-max-value="10"')

    others = [ { name: "Rui", email: "Rui@Example.com " }, { name: "", email: "" }, { name: "Rui again", email: "rui@example.com" },
      { name: "", email: "marta@example.com" }, { name: "", email: "ana@example.com" } ]
    post guest_booking_path(link), params: { start: slot.iso8601, name: "Marta", email: "marta@example.com", others: }
    expect(link.reload.other_guests).to eq([ { "name" => "Rui", "email" => "rui@example.com" }, { "name" => "", "email" => "ana@example.com" } ])
    follow_redirect!
    expect(response.body).to include("Also invited: Rui, ana@example.com")
    expect(user.alerts.sole.body).to eq("Thu 3 Dec, 16:30–17:15 · with Rui, ana@example.com")
  end

  it "asks again when someone invited along has no valid email, keeping the rows" do
    post guest_booking_path(link), params: { start: slot.iso8601, name: "Marta", email: "marta@example.com", others: [ { name: "Rui", email: "" } ] }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Check the emails of the people you&#39;re inviting.", 'value="Rui"')
    expect(link.reload).to be_open
  end

  context "once booked" do
    before { Booker.new(link).book(starts_at: slot, name: "Marta", email: "marta@example.com") }

    it "can be moved" do
      patch guest_booking_path(link), params: { start: Time.zone.local(2026, 12, 4, 15).iso8601 }
      expect(link.reload.starts_at).to eq(Time.zone.local(2026, 12, 4, 15))
    end

    it "can be cancelled until his notice before, not after" do
      delete guest_booking_path(link)
      expect(link.reload).to be_cancelled

      other = create(:booking_link, user:, calendar:, status: "booked", starts_at: 11.hours.from_now, ends_at: 11.hours.from_now + 30.minutes)
      delete guest_booking_path(other)
      expect(other.reload).to be_booked
    end

    it "follows his notice as it is now, down to none: then until it starts" do
      soon = create(:booking_link, user:, calendar:, status: "booked", starts_at: 2.hours.from_now, ends_at: 2.hours.from_now + 30.minutes)
      get guest_booking_path(soon)
      expect(response.body).not_to include("Reschedule")

      user.update!(min_notice_minutes: 0)
      get guest_booking_path(soon)
      expect(response.body).to include("Reschedule", "You can until it starts.")
      delete guest_booking_path(soon)
      expect(soon.reload).to be_cancelled
    end

    it "hands out an .ics" do
      get guest_booking_ics_path(link)
      expect(response.media_type).to eq("text/calendar")
      expect(response.body).to include("DTSTART:20261203T163000Z", "SUMMARY:Kick-off · Hugo Bento")
    end

    it "can't be booked a second time" do
      post guest_booking_path(link), params: { start: Time.zone.local(2026, 12, 4, 15).iso8601, name: "X", email: "x@example.com" }
      expect(link.reload.starts_at).to eq(slot)
    end
  end

  it "is a 404 for an unknown token" do
    get "/b/#{"x" * 24}"
    expect(response).to have_http_status(:not_found)
  end

  describe "rate limits" do
    it "turns away an address that hammers the booking pages" do
      link = create(:booking_link)
      120.times { get guest_booking_path(link) }
      expect(response).to have_http_status(:ok)
      get guest_booking_path(link)
      expect(response).to have_http_status(:too_many_requests)
    end
  end

  it "says plainly when the link is off or has closed, in their language, with a way to write" do
    link.update!(status: "cancelled", cancelled_at: Time.current)
    get guest_booking_path(link, lang: "pt")
    expect(response.body).to include("Esta chamada foi cancelada", "Escrever a Hugo")
    link.update!(status: "open", closes_on: Date.current - 1, opens_on: Date.current - 5)
    get guest_booking_path(link, lang: "es")
    expect(response.body).to include("Este enlace ya se cerró")
  end
end
