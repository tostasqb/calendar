# Public, static pages Google's OAuth consent screen links to.
class PagesController < ApplicationController
  allow_unauthenticated_access
  layout "plain"

  helper_method :operator, :contact_email

  def privacy; end
  def terms; end

  private

  def operator = User.owner&.display_name.presence || "The operator of this site"
  def contact_email = ENV["CONTACT_EMAIL"].presence || User.owner&.email
end
