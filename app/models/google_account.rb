# One connected Google account (business Workspace, personal Gmail, …). Each
# has its own OAuth tokens; demo accounts (db/seeds.rb) have none and never
# talk to Google.
class GoogleAccount < ApplicationRecord
  belongs_to :user
  has_many :calendars, dependent: :destroy

  encrypts :refresh_token, :access_token
  normalizes :email, with: ->(email) { email.strip.downcase }

  def connected? = refresh_token.present?

  def client = GoogleCalendar::Client.new(self)
end
