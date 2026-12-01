# WebMock blocks every real request; these build Google's answers.
module GoogleStubs
  API = "https://www.googleapis.com/calendar/v3"

  def stub_google(method, path, body: {}, status: 200, query: hash_including({}))
    stub_request(method, "#{API}#{path}").with(query:)
      .to_return(status:, body: body.to_json, headers: { "Content-Type" => "application/json" })
  end

  def stub_free_busy(busy = [])
    stub_google(:post, "/freeBusy", body: { "calendars" => { "x" => { "busy" => busy.map { { "start" => it.first.utc.iso8601, "end" => it.last.utc.iso8601 } } } } })
  end
end

RSpec.configure { |config| config.include GoogleStubs }
