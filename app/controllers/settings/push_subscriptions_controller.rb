# The browser's half of "Turn on notifications" (push_controller.js): it
# posts the subscription PushManager gave it, and deletes it on "Turn off".
# JSON in, a status code out.
class Settings::PushSubscriptionsController < ApplicationController
  DEVICES = 5 # a phone or two, a laptop: more is someone making them up
  rate_limit to: 10, within: 10.minutes, only: :create

  def create
    return head :not_found unless PushKeys.configured?

    attrs = params.expect(subscription: [ :endpoint, keys: %i[p256dh auth] ])
    keys = attrs.fetch(:keys, {})
    subscription = PushSubscription.find_or_initialize_by(endpoint: attrs[:endpoint].to_s)
    # An endpoint seen under another session moves only with the same keys,
    # which only that browser has.
    if subscription.persisted? && !subscription.same_keys?(keys[:p256dh], keys[:auth])
      return head :unprocessable_content
    end

    subscription.assign_attributes(user: Current.user, session: Current.session,
      p256dh: keys[:p256dh], auth: keys[:auth], user_agent: request.user_agent.to_s.first(255))
    return head(:unprocessable_content) unless subscription.save
    Current.user.push_subscriptions.order(updated_at: :desc).offset(DEVICES).destroy_all
    head :created
  end

  def destroy
    endpoint = params.expect(subscription: [ :endpoint ])[:endpoint].to_s
    Current.user.push_subscriptions.find_by!(endpoint:).destroy
    head :no_content
  end
end
