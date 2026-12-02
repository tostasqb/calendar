# Sends one alert to every device he turned notifications on for.
# A device that fails is skipped and tried again a couple of times, a few
# minutes apart (not for reminders: late is worse than none). 404/410 means
# the browser dropped the subscription, so the row goes.
class PushDeliveryJob < ApplicationJob
  queue_as :default
  discard_on ActiveJob::DeserializationError

  TIMEOUT = 10 # a push service that doesn't answer mustn't hold a worker
  RETRIES = 3

  def perform(alert, only: nil, attempt: 1)
    return unless PushKeys.configured?

    devices = alert.user.push_subscriptions
    devices = devices.where(id: only) if only
    message = payload(alert).to_json
    failed = devices.to_a.reject { deliver(it, alert, message) }.map(&:id)
    return if failed.empty? || alert.reminder? || attempt >= RETRIES

    self.class.set(wait: (2 * attempt).minutes).perform_later(alert, only: failed, attempt: attempt + 1)
  end

  private

  # A later push with the same tag replaces the earlier one on the lock screen.
  def payload(alert)
    { title: alert.title, body: alert.body.to_s, url: alert.url.presence || "/", tag: alert.key.first(64) }
  end

  def deliver(subscription, alert, message)
    WebPush.payload_send(
      message:, endpoint: subscription.endpoint, p256dh: subscription.p256dh, auth: subscription.auth,
      vapid: PushKeys.vapid, ttl: (alert.reminder? ? 30.minutes : 1.day).to_i, urgency: alert.reminder? ? "high" : "normal",
      open_timeout: TIMEOUT, read_timeout: TIMEOUT
    )
    subscription.update_column(:last_used_at, Time.current)
    true
  rescue WebPush::ExpiredSubscription, WebPush::InvalidSubscription
    subscription.destroy
    true # nothing to try again
  rescue StandardError => error
    Rails.logger.warn("[push] alert #{alert.id} to device #{subscription.id} failed: #{error.class}: #{error.message.lines.first&.strip}")
    false
  end
end
