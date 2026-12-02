# The open page (/open): the owner's free times for the next days, read
# only, in the visitor's time zone and language, so anyone he gives the
# address to can pick a moment and write to him. Free/busy only: never what
# an event is. Off unless he turned it on (Settings › Profile).
class OpenController < ApplicationController
  include GuestLocale
  include GuestZone

  allow_unauthenticated_access
  skip_around_action :in_owner_zone
  around_action :in_its_owner_zone
  rate_limit to: 120, within: 1.minute, name: "open-page", store: Guest::BookingsController::RATE_LIMITS, with: -> { head :too_many_requests }
  helper_method :owner

  layout "guest"

  SHORTEST = 30 # minutes: shorter gaps aren't worth offering

  def show
    return render(:closed, status: :not_found) unless owner&.open_page
    remember_zone
    windows = (Date.current...(Date.current + owner.open_days)).flat_map { Availability.new(owner, it).free_windows(shortest: SHORTEST) }
    @days = by_visitor_day(windows)
  end

  private

  # Free times under the visitor's own days: his evening can be their next
  # morning, and a window crossing their midnight is shown on both days.
  def by_visitor_day(windows)
    days = Hash.new { |h, k| h[k] = [] }
    windows.each do |w|
      from = w.starts_at.in_time_zone(guest_zone)
      while from < w.ends_at
        day = from.to_date
        midnight = guest_zone.local(day.year, day.month, day.day) + 1.day
        to = [ w.ends_at, midnight ].min
        days[day] << Availability::Window.new(from, to) if to - from >= SHORTEST.minutes
        from = midnight
      end
    end
    days.sort.to_h
  end

  def owner = @owner ||= User.owner

  def in_its_owner_zone(&) = Time.use_zone(owner&.zone || Time.zone, &)
end
