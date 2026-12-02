# Settings (behind his initials): everything set rarely, in one list.
class Settings::HomeController < ApplicationController
  def show
    @user = Current.user
    @accounts = @user.google_accounts.order(:id)
  end
end
