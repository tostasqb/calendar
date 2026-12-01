# The guest's language: ?lang= (remembered), else the first of their
# browser's languages we speak, else English.
module GuestLocale
  extend ActiveSupport::Concern
  SPOKEN = %w[en pt es].freeze

  included do
    around_action :in_guest_locale
  end

  private

  def in_guest_locale(&)
    cookies.permanent[:lang] = params[:lang] if params[:lang].in?(SPOKEN)
    I18n.with_locale(guest_locale, &)
  end

  def guest_locale
    return cookies[:lang] if cookies[:lang].in?(SPOKEN)
    request.headers["Accept-Language"].to_s.split(",").map { it.split(";").first.to_s.strip[0, 2].downcase }.find { it.in?(SPOKEN) } || "en"
  end
end
