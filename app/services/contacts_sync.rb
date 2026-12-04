# Copies one account's saved Google contacts (People API, read only): the
# whole list each time (a few thousand at most, 1000 a page), so a contact
# deleted in Google goes here too. Contacts without an email are skipped:
# nothing here can invite them.
#
# An account connected before contacts were asked for answers 403 until he
# signs in with it again; that's remembered (NO_CONSENT) for Settings to
# say, and nothing else about the account is affected.
class ContactsSync
  NO_CONSENT = "reconnect"

  def initialize(account)
    @account = account
  end

  def run
    return unless @account.connected?
    seen = []
    page_token = nil
    loop do
      page = @account.client.contacts(page_token:)
      seen.concat(Array(page["connections"]).filter_map { store(it) })
      page_token = page["nextPageToken"] or break
    end
    @account.contacts.where.not(resource_name: seen).delete_all
    @account.update!(contacts_error: nil, contacts_synced_at: Time.current)
  rescue GoogleCalendar::Error => error
    raise unless error.status == 403 || error.is_a?(GoogleCalendar::AuthError)
    @account.update!(contacts_error: error.message.include?("scope") ? NO_CONSENT : error.message.truncate(200))
  end

  private

  def store(person)
    emails = Array(person["emailAddresses"]).filter_map { it["value"].to_s.strip.downcase.presence }.uniq
    return if emails.empty?
    attributes = { email: emails.first, emails:, name: primary(person["names"])&.dig("displayName"), organization: primary(person["organizations"])&.dig("name") }
    contact = @account.contacts.find_or_initialize_by(resource_name: person["resourceName"])
    begin
      contact.update!(attributes)
    rescue ActiveRecord::RecordNotUnique # the other sync just added it
      @account.contacts.find_by!(resource_name: person["resourceName"]).update!(attributes)
    end
    contact.resource_name
  end

  def primary(list) = Array(list).find { it.dig("metadata", "primary") } || Array(list).first
end
