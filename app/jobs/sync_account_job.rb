# Right after connecting an account, and "Sync now".
class SyncAccountJob < ApplicationJob
  queue_as :default

  def perform(account)
    CalendarSync.new(account).run
  end
end
