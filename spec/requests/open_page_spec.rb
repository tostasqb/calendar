require "rails_helper"

# Spec time: Tue 1 Dec 2026, 10:00 Lisbon. Default hours: weekdays 10:00–12:30, 15:00–18:00; 12 h notice.
RSpec.describe "The open page" do
  let!(:user) { create(:user, name: "Hugo Bento", open_page: true, open_days: 7) }
  let(:calendar) { create(:calendar, google_account: create(:google_account, user:)) }

  it "shows his free times, never what his events are, in the visitor's zone and language" do
    create(:event, calendar:, title: "Dentist", starts_at: Time.zone.local(2026, 12, 2, 10), ends_at: Time.zone.local(2026, 12, 2, 12, 30))
    get open_path(tz: "Europe/Madrid", lang: "es")
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Cuándo está libre Hugo", "Dile a Hugo", "16:00–19:00")
    # Whoever has the address knows him: no e-mail on the page.
    expect(response.body).not_to include("Dentist", "mailto:", user.email)
    expect(response.body).to include(">Privacidad<")
  end

  it "puts free times under the visitor's own days, splitting at their midnight" do
    user.update!(working_hours: (1..5).to_h { [ it.to_s, [ [ 15 * 60, 22 * 60 ] ] ] })
    get open_path(tz: "Asia/Tokyo")
    body = response.body
    # His Wed 2 Dec 15:00–22:00 Lisbon is Thu 00:00–07:00 in Tokyo.
    expect(body).to match(/Thursday 3 December<\/span>\s*<span class="open-day__times">\s*<span class="open-slot">00:00–07:00/)
    expect(body).not_to include("Wednesday 2 December")
  end

  it "stays shut until he opens it" do
    user.update!(open_page: false)
    get open_path
    expect(response).to have_http_status(:not_found)
    expect(response.body).to include("This page isn&#39;t open")
  end

  it "is switched on from his profile" do
    user.update!(open_page: false)
    sign_in_as(user)
    patch settings_profile_path, params: { user: { open_page: "1", open_days: 14, link_minutes: 30, link_window_days: 14 } }
    expect(user.reload).to have_attributes(open_page: true, open_days: 14)
    get settings_profile_path
    expect(response.body).to include("http://www.example.com/open", "www.example.com/open</span>", ">On<")
  end

  it "shows no address on his profile while it's off" do
    user.update!(open_page: false)
    sign_in_as(user)
    get settings_profile_path
    expect(response.body).to include(">Off<", "the address says the page is closed")
    expect(response.body).not_to include("http://www.example.com/open")
  end
end
