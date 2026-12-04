# One connected Google account (business Workspace, personal Gmail, …). Each
# has its own OAuth tokens; demo accounts (db/seeds.rb) have none and never
# talk to Google.
class GoogleAccount < ApplicationRecord
  belongs_to :user
  has_many :calendars, dependent: :destroy
  has_many :contacts, dependent: :delete_all

  encrypts :refresh_token, :access_token
  normalizes :email, with: ->(email) { email.strip.downcase }

  def connected? = refresh_token.present?

  # Connected before contacts were asked for: only signing in again adds them.
  def contacts_need_consent? = contacts_error == ContactsSync::NO_CONSENT

  def client = GoogleCalendar::Client.new(self)
end
