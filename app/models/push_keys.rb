# The VAPID key pair Web Push signs with, from ENV. Without a real pair the
# feature is simply not there: Settings says so and nothing is sent.
#   bin/rails runner 'puts WebPush.generate_key.to_h'
module PushKeys
  module_function

  def vapid
    { subject: ENV["VAPID_SUBJECT"].presence || "https://#{ENV.fetch("APP_HOST", "localhost")}",
      public_key: ENV["VAPID_PUBLIC_KEY"], private_key: ENV["VAPID_PRIVATE_KEY"] }
  end

  def public_key = ENV["VAPID_PUBLIC_KEY"]

  # Present and a matching pair: the public key is derived from the private
  # one and compared, so a placeholder or a key from another pair never shows
  # "on" while every push is refused.
  def configured?
    return false unless vapid[:public_key].present? && vapid[:private_key].present?
    number = OpenSSL::BN.new(Base64.urlsafe_decode64(vapid[:private_key]), 2)
    point = OpenSSL::PKey::EC::Group.new("prime256v1").generator.mul(number).to_octet_string(:uncompressed)
    point == Base64.urlsafe_decode64(public_key)
  rescue StandardError
    false
  end
end
