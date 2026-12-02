# Settings › Notifications: this device on or off, what he wants to hear
# about, and a test.
class Settings::NotificationsController < ApplicationController
  SWITCHES = %i[notify_bookings notify_invitations notify_changes notify_reminders].freeze

  def edit
    @user = Current.user
    @devices = @user.push_subscriptions.order(updated_at: :desc)
  end

  def update
    Current.user.update!(params.expect(user: SWITCHES))
    redirect_to settings_notifications_path, status: :see_other
  end

  def test
    Alert.notify(Current.user, "test", key: "test:#{SecureRandom.hex(4)}", title: "Notifications work",
      body: "This is how invitations, bookings and reminders will reach you.", url: alerts_path)
    redirect_to settings_notifications_path, notice: "Sent. It should arrive in a few seconds.", status: :see_other
  end
end
