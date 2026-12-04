# Public, static pages Google's OAuth consent screen links to.
class PagesController < ApplicationController
  allow_unauthenticated_access
  layout "plain"

  helper_method :operator, :contact_email, :contact_url, :contact_name

  def privacy; end
  def terms; end

  private

  def operator = User.owner&.display_name.presence || "The operator of this site"
  def contact_email = ENV["CONTACT_EMAIL"].presence || User.owner&.email
  # A web page to reach him at instead of an address (his own site).
  def contact_url = ENV["CONTACT_URL"].presence&.then { it if it.match?(%r{\Ahttps?://}) }
  def contact_name = User.owner&.first_name.presence || "us"
end
