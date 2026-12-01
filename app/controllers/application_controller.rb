class ApplicationController < ActionController::Base
  include Authentication

  allow_browser versions: :modern
  around_action :in_owner_zone

  private

  # Every date and time on the owner's screens is in his zone; guests' pages
  # convert to theirs explicitly (Guest::BookingsController).
  def in_owner_zone(&)
    zone = Current.user&.zone || User.owner&.zone || Time.zone
    Time.use_zone(zone, &)
  end
end
