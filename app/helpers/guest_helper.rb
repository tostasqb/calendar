module GuestHelper
  def guest_time(time) = time.in_time_zone(guest_zone).strftime("%H:%M")

  def guest_day(time_or_date, format = :guest_day)
    value = time_or_date.respond_to?(:in_time_zone) && !time_or_date.is_a?(Date) ? time_or_date.in_time_zone(guest_zone).to_date : time_or_date
    l(value, format:)
  end

  # Their clock and the owner's differ? Then say what time it is for him too.
  def owner_differs?(time) = time.in_time_zone(guest_zone).utc_offset != time.in_time_zone(owner.zone).utc_offset

  def zone_label(zone) = zone.tzinfo.friendly_identifier(true)

  def zone_options
    zones = ActiveSupport::TimeZone.all.uniq { it.tzinfo.name }
    options_for_select(zones.map { [ it.to_s, it.tzinfo.name ] }, guest_zone.tzinfo.name)
  end

  def owner_first_name = owner.first_name
end
