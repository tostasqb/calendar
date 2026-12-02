require "rails_helper"

RSpec.describe "Notifications" do
  let(:user) { create(:user) }
  let(:keys) { WebPush.generate_key }
  let(:endpoint) { "https://fcm.googleapis.com/fcm/send/abc" }
  let(:p256dh) { Base64.urlsafe_encode64(OpenSSL::PKey::EC.generate("prime256v1").public_key.to_octet_string(:uncompressed), padding: false) }
  let(:auth) { Base64.urlsafe_encode64(SecureRandom.bytes(16), padding: false) }

  around do |example|
    ENV["VAPID_PUBLIC_KEY"], ENV["VAPID_PRIVATE_KEY"] = keys.public_key, keys.private_key
    example.run
  ensure
    ENV.delete("VAPID_PUBLIC_KEY")
    ENV.delete("VAPID_PRIVATE_KEY")
  end

  before { sign_in_as(user) }

  it "remembers this device and pushes alerts to it" do
    get settings_notifications_path
    expect(response.body).to include("Turn on notifications", "Bookings", "Reminders")

    post settings_push_subscription_path, params: { subscription: { endpoint:, keys: { p256dh:, auth: } } }, as: :json
    expect(response).to have_http_status(:created)
    expect(user.push_subscriptions.sole.endpoint).to eq(endpoint)

    push = stub_request(:post, endpoint).to_return(status: 201)
    perform_enqueued_jobs { post settings_test_notification_path }
    expect(push).to have_been_requested
  end

  it "refuses an endpoint that isn't a browser's push service" do
    post settings_push_subscription_path, params: { subscription: { endpoint: "https://evil.example/x", keys: { p256dh:, auth: } } }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "forgets a device the push service says is gone" do
    device = user.push_subscriptions.create!(session: user.sessions.last, endpoint:, p256dh:, auth:)
    stub_request(:post, endpoint).to_return(status: 410)
    alert = user.alerts.create!(kind: "test", key: "t", title: "Hi")
    PushDeliveryJob.perform_now(alert)
    expect { device.reload }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "lists alerts and marks them read" do
    user.alerts.create!(kind: "invitation", key: "k", title: "Ana invited you: Planning", url: "/e/x")
    get week_path("2026-11-30")
    expect(response.body).to include("Inbox (1 new)")
    get alerts_path
    expect(response.body).to include("Ana invited you: Planning")
    expect(user.alerts.unread).to be_empty
  end

  it "saves which kinds he wants" do
    patch settings_notifications_path, params: { user: { notify_changes: "0" } }
    expect(user.reload.notify_changes).to be(false)
  end
end
