# One connected account's view of the Google Calendar API v3. Access tokens
# last an hour and are refreshed on demand with the stored refresh token.
#
# Scopes (config/initializers/omniauth.rb): calendar.readonly for the
# calendar list, events and freeBusy; calendar.events to write bookings;
# contacts.readonly for his saved contacts (the People API, same tokens).
module GoogleCalendar
  class Client
    API = "https://www.googleapis.com/calendar/v3"
    PEOPLE_API = "https://people.googleapis.com/v1"
    TOKEN_URL = "https://oauth2.googleapis.com/token"

    def initialize(account)
      @account = account
    end

    def calendar_list
      paginate("/users/me/calendarList", { minAccessRole: "freeBusyReader" })
    end

    # One page. singleEvents expands recurring events into instances, so the
    # app never evaluates an RRULE. Incremental pages include cancellations.
    def events(calendar_id, sync_token: nil, time_min: nil, page_token: nil)
      params = { singleEvents: true, maxResults: 2500, pageToken: page_token }
      if sync_token
        params[:syncToken] = sync_token
      else
        params[:timeMin] = time_min&.utc&.iso8601
      end
      request(:get, "/calendars/#{escape(calendar_id)}/events", params:)
    end

    # sendUpdates=all: Google itself emails the guest the invite, so this app
    # sends no mail.
    def insert_event(calendar_id, body)
      request(:post, "/calendars/#{escape(calendar_id)}/events",
        params: { conferenceDataVersion: 1, sendUpdates: "all" }, body:)
    end

    def get_event(calendar_id, event_id)
      request(:get, "/calendars/#{escape(calendar_id)}/events/#{escape(event_id)}")
    end

    def patch_event(calendar_id, event_id, body)
      request(:patch, "/calendars/#{escape(calendar_id)}/events/#{escape(event_id)}",
        params: { conferenceDataVersion: 1, sendUpdates: "all" }, body:)
    end

    def delete_event(calendar_id, event_id)
      request(:delete, "/calendars/#{escape(calendar_id)}/events/#{escape(event_id)}", params: { sendUpdates: "all" })
    rescue Error => error
      raise unless error.status.in?([ 404, 410 ]) # already gone is what we wanted
    end

    # Busy intervals per calendar, straight from Google (ignores our mirror).
    def busy(calendar_ids, from, to)
      body = { timeMin: from.utc.iso8601, timeMax: to.utc.iso8601, items: calendar_ids.map { { id: it } } }
      response = request(:post, "/freeBusy", body:)
      response.fetch("calendars", {}).flat_map do |_id, calendar|
        calendar.fetch("busy", []).map { Time.iso8601(it["start"])...Time.iso8601(it["end"]) }
      end
    end

    # One page of his saved contacts: names, addresses, company.
    def contacts(page_token: nil)
      request(:get, "#{PEOPLE_API}/people/me/connections",
        params: { personFields: "names,emailAddresses,organizations", pageSize: 1000, pageToken: page_token })
    end

    private

    def paginate(path, params)
      items = []
      page_token = nil
      loop do
        page = request(:get, path, params: params.merge(pageToken: page_token))
        items.concat(page.fetch("items", []))
        page_token = page["nextPageToken"] or break
      end
      items
    end

    def request(method, path, params: {}, body: nil, retried: false)
      url = path.start_with?("https://") ? path : API + path
      response = connection.run_request(method, url, body&.to_json, headers) do |req|
        req.params.update(params.compact)
      end
      return response.body.presence || {} if response.success?

      if response.status == 401 && !retried
        refresh!
        return request(method, path, params:, body:, retried: true)
      end
      raise GoneError.new("sync token expired", status: 410) if response.status == 410
      raise Error.new(error_message(response), status: response.status)
    end

    def headers
      { "Authorization" => "Bearer #{access_token}", "Content-Type" => "application/json" }
    end

    def access_token
      refresh! if @account.access_token.blank? || @account.access_token_expires_at.nil? || @account.access_token_expires_at < 1.minute.from_now
      @account.access_token
    end

    def refresh!
      raise AuthError, "no refresh token" unless @account.refresh_token
      response = Faraday.post(TOKEN_URL, {
        client_id: ENV["GOOGLE_CLIENT_ID"], client_secret: ENV["GOOGLE_CLIENT_SECRET"],
        refresh_token: @account.refresh_token, grant_type: "refresh_token"
      })
      payload = JSON.parse(response.body)
      raise AuthError.new(payload["error_description"] || payload["error"], status: response.status) unless response.success?
      @account.update!(access_token: payload["access_token"], access_token_expires_at: payload["expires_in"].to_i.seconds.from_now)
    end

    def connection
      @connection ||= Faraday.new do |f|
        f.response :json, content_type: /\bjson$/
        f.options.timeout = 20
        f.options.open_timeout = 5
      end
    end

    def error_message(response)
      body = response.body
      message = body.is_a?(Hash) ? body.dig("error", "message") : body.to_s
      "Google #{response.status}: #{message.to_s.truncate(200)}"
    end

    def escape(id) = ERB::Util.url_encode(id)
  end
end
