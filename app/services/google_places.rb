# Place suggestions for an event's "Where", as Google Calendar gives them:
# Google's Places API (New) Autocomplete, asked from the server so the key
# (GOOGLE_MAPS_API_KEY, a server key with only the Places API allowed) never
# reaches the browser. No key, or Google failing: no suggestions, and the
# field is a plain text field as before.
#
# A session token per typing session (the field makes one) lets Google count
# the keystrokes of one search as one.
class GooglePlaces
  URL = "https://places.googleapis.com/v1/places:autocomplete"

  Suggestion = Data.define(:text, :main, :secondary)

  def self.configured? = ENV["GOOGLE_MAPS_API_KEY"].present?

  def initialize(key: ENV["GOOGLE_MAPS_API_KEY"])
    @key = key
  end

  def suggest(input, session: nil, language: "en")
    return [] if @key.blank? || input.to_s.strip.length < 3
    body = { input: input.to_s.strip.first(200), languageCode: language, sessionToken: session.to_s[/\A[\w-]{8,64}\z/] }.compact
    response = Faraday.post(URL, body.to_json, "Content-Type" => "application/json", "X-Goog-Api-Key" => @key) do |req|
      req.options.timeout = 4
      req.options.open_timeout = 2
    end
    return [] unless response.success?
    Array(JSON.parse(response.body)["suggestions"]).filter_map do |item|
      place = item["placePrediction"] or next
      Suggestion.new(text: place.dig("text", "text"), main: place.dig("structuredFormat", "mainText", "text") || place.dig("text", "text"),
        secondary: place.dig("structuredFormat", "secondaryText", "text"))
    end
  rescue Faraday::Error, JSON::ParserError
    []
  end
end
