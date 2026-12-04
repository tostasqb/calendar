# His saved Google contacts, every account (config/recurring.yml, hourly; and
# right after an account is connected).
class ContactsSyncJob < ApplicationJob
  queue_as :default

  # One account's trouble (Google down, a timeout) leaves the others to sync;
  # the next hour tries it again.
  def perform(account = nil)
    (account ? [ account ] : GoogleAccount.all).each do |each_account|
      ContactsSync.new(each_account).run
    rescue StandardError => error
      Rails.error.report(error, context: { google_account_id: each_account.id })
    end
  end
end
