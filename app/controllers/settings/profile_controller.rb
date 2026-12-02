# Settings › Profile: how guests see him, his time zones, and what a new
# booking link starts with.
class Settings::ProfileController < ApplicationController
  def edit
    @user = Current.user
  end

  def update
    @user = Current.user
    attrs = params.expect(user: %i[name time_zone second_time_zone link_minutes link_window_days link_meet open_page open_days])
    attrs[:second_time_zone] = attrs[:second_time_zone].presence
    if @user.update(attrs)
      # All-day events are kept as midnights in his zone: a new zone means
      # fetching every calendar again.
      if @user.saved_change_to_time_zone?
        @user.calendars.update_all(sync_token: nil)
        @user.google_accounts.each { SyncAccountJob.perform_later(it) }
      end
      redirect_to settings_profile_path, notice: "Saved.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end
end
