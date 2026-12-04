# Suggestions for an event's "Where" (place_controller.js): places he has
# used before in his events first, then Google Maps' (GooglePlaces).
class PlacesController < ApplicationController
  def suggest
    query = params[:q].to_s.strip.first(200)
    return render(json: []) if query.length < 2

    used = Event.where(calendar_id: Current.user.calendars.select(:id))
      .where("events.location ILIKE ?", "%#{Event.sanitize_sql_like(query)}%")
      .group(:location).order(Arel.sql("max(events.starts_at) DESC")).limit(3).pluck(:location)
    places = GooglePlaces.new.suggest(query, session: params[:session]).reject { |place| used.include?(place.text) }
    render json: used.map { { text: it, main: it, secondary: "Used before", used: true } } +
      places.first(5).map { { text: it.text, main: it.main, secondary: it.secondary } }
  end
end
