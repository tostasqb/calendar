class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[new dev]
  layout "plain"

  def new
    redirect_to root_path if authenticated?
  end

  def destroy
    terminate_session
    redirect_to sign_in_path, status: :see_other
  end

  # Development only (routes): sign in as the seeded owner without Google,
  # so the app can be tried before any OAuth client exists.
  def dev
    user = User.owner or return redirect_to(sign_in_path, alert: "Run bin/rails db:seed first.")
    start_new_session_for(user)
    redirect_to root_path
  end
end
