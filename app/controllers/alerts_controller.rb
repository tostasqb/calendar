# Everything he's been told about, newest first (the bell). Opening the list
# marks it read.
class AlertsController < ApplicationController
  def index
    @alerts = Current.user.alerts.recent.where.not(kind: "test").limit(100).to_a
    # Invitations still waiting for his answer get Yes / Maybe / No in place.
    ids = @alerts.select { it.kind == "invitation" }.filter_map { it.url.to_s[%r{\A/e/([^/?]+)}, 1] }
    @pending = Event.where(google_id: ids, calendar: Current.user.calendars.shown, response_status: "needsAction", mine: false)
      .where("ends_at > ?", Time.current).includes(:calendar).index_by(&:google_id)
    Current.user.alerts.unread.update_all(read_at: Time.current)
  end
end
