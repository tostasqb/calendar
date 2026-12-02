# Everything he's been told about, newest first (the bell). Opening the list
# marks it read.
class AlertsController < ApplicationController
  def index
    @alerts = Current.user.alerts.recent.where.not(kind: "test").limit(100).to_a
    Current.user.alerts.unread.update_all(read_at: Time.current)
  end

  def read
    Current.user.alerts.unread.update_all(read_at: Time.current)
    redirect_back_or_to alerts_path, status: :see_other
  end
end
