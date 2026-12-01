# Every connected Google account, every few minutes (config/recurring.yml).
class SyncAllJob < ApplicationJob
  queue_as :default

  def perform
    GoogleAccount.find_each { |account| CalendarSync.new(account).run if account.connected? }
  end
end
