# One device that receives his pushes (the installed app on a phone, a
# browser). Kept until the push service says the device is gone (404/410)
# or he signs out on it (the row goes with its session).
class PushSubscription < ApplicationRecord
  # The server POSTs to whatever endpoint is stored, so only the browsers'
  # own push services are accepted.
  PUSH_SERVICES = /(\A|\.)(fcm\.googleapis\.com|android\.googleapis\.com|push\.apple\.com|push\.services\.mozilla\.com|notify\.windows\.com)\z/

  belongs_to :user
  belongs_to :session

  validates :endpoint, presence: true, uniqueness: true, length: { maximum: 2048 }
  validate :endpoint_is_a_push_service
  # P-256 public key (65 bytes) and the 16-byte auth secret, base64url.
  validate { errors.add(:p256dh, :invalid) unless decoded_size(p256dh) == 65 }
  validate { errors.add(:auth, :invalid) unless decoded_size(auth) == 16 }

  def same_keys?(p256dh, auth) = self.p256dh == p256dh && self.auth == auth

  private

  def endpoint_is_a_push_service
    uri = URI.parse(endpoint.to_s)
    errors.add(:endpoint, :invalid) unless uri.is_a?(URI::HTTPS) && uri.host.to_s.match?(PUSH_SERVICES) && uri.userinfo.nil? && uri.port == 443
  rescue URI::InvalidURIError
    errors.add(:endpoint, :invalid)
  end

  def decoded_size(value)
    return 0 unless value.is_a?(String) && value.match?(/\A[A-Za-z0-9_-]+={0,2}\z/)
    Base64.urlsafe_decode64(value.delete("=").then { it + "=" * (-it.size % 4) }).bytesize
  rescue ArgumentError
    0
  end
end
