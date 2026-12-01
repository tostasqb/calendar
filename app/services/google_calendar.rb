# The few Google Calendar REST calls this app makes (Client), and how they fail.
module GoogleCalendar
  class Error < StandardError
    attr_reader :status

    def initialize(message = nil, status: nil)
      super(message)
      @status = status
    end
  end

  # The refresh token was revoked or expired: only reconnecting fixes it.
  class AuthError < Error; end

  # 410 on an incremental sync: the sync token is too old; sync in full.
  class GoneError < Error; end
end
