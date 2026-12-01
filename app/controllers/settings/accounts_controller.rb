class Settings::AccountsController < ApplicationController
  before_action { @account = Current.user.google_accounts.find(params[:id]) }

  def sync
    SyncAccountJob.perform_later(@account)
    redirect_to settings_calendars_path, notice: "Syncing #{@account.email}…", status: :see_other
  end

  # Its calendars and their events go; bookings already made stay in Google.
  def destroy
    @account.destroy!
    redirect_to settings_calendars_path, notice: "#{@account.email} is disconnected.", status: :see_other
  end
end
