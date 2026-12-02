class ApplicationController < ActionController::Base
  include Authentication

  allow_browser versions: :modern
  around_action :in_owner_zone
  helper_method :swipe_paths

  private

  # The screens before and after this one, for swiping (Day, 3 days, Week,
  # Month set it); nil elsewhere.
  def swipe_paths = @swipe_paths

  # Every date and time on the owner's screens is in his zone; guests' pages
  # convert to theirs explicitly (Guest::BookingsController).
  def in_owner_zone(&)
    zone = Current.user&.zone || User.owner&.zone || Time.zone
    Time.use_zone(zone, &)
  end
end
