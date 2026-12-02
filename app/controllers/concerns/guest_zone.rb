# A visitor's time zone on the public pages (a booking link, the open
# page): ?tz= (picked from the list, remembered), else the browser's (the
# guest_tz cookie timezone_controller.js sets), else the owner's.
module GuestZone
  extend ActiveSupport::Concern

  included do
    helper_method :guest_zone
  end

  private

  def guest_zone
    @guest_zone ||= zone_named(params[:tz]) || zone_named(cookies[:guest_tz]) || owner.zone
  end

  def zone_named(name)
    name.present? && ActiveSupport::TimeZone[name.to_s].presence
  rescue ArgumentError, TZInfo::InvalidTimezoneIdentifier
    nil
  end

  # A zone picked from the list sticks for this browser.
  def remember_zone
    cookies.permanent[:guest_tz] = params[:tz] if params[:tz].present? && zone_named(params[:tz])
  end
end
