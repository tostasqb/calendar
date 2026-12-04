# Google's OAuth callback. Signed out, it signs the owner in (only addresses
# User.may_sign_in? allows); signed in, it connects one more account. Either
# way the account's tokens are stored and a first sync is queued.
class GoogleAccountsController < ApplicationController
  allow_unauthenticated_access only: %i[create failure]

  def create
    auth = request.env["omniauth.auth"]
    email = auth.info.email.to_s.downcase
    connecting = authenticated?

    unless connecting || User.may_sign_in?(email)
      return redirect_to sign_in_path, alert: "#{email} can't sign in here."
    end

    user = Current.user || GoogleAccount.find_by(email:)&.user || User.owner || User.create!(email:, name: auth.info.name.to_s)
    account = user.google_accounts.find_or_initialize_by(email:)
    account.name = auth.info.name
    account.refresh_token = auth.credentials.refresh_token if auth.credentials.refresh_token.present?
    account.access_token = auth.credentials.token
    account.access_token_expires_at = Time.zone.at(auth.credentials.expires_at) if auth.credentials.expires_at
    account.sync_error = nil
    account.save!
    user.update!(name: auth.info.name.to_s) if user.name.blank?
    SyncAccountJob.perform_later(account)
    ContactsSyncJob.perform_later(account)

    if connecting
      redirect_to settings_calendars_path, notice: "#{email} is connected. Its calendars appear in a moment."
    else
      start_new_session_for(user)
      redirect_to after_authentication_url
    end
  end

  # OmniAuth's own failure keys, in words; anything else in the address is
  # someone's text, never shown back.
  FAILURES = { "access_denied" => "access was refused", "invalid_credentials" => "the sign-in didn't go through",
               "csrf_detected" => "the sign-in expired, try again", "timeout" => "Google took too long",
               "ActionController::InvalidAuthenticityToken" => "the sign-in expired, try again" }.freeze

  def failure
    reason = FAILURES.fetch(params[:message].to_s, "something went wrong")
    redirect_to(authenticated? ? settings_calendars_path : sign_in_path, alert: "Google didn't connect: #{reason}.")
  end
end
