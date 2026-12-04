# One of his saved Google contacts (an account's "Contacts", through the
# People API), kept so a guest field or search can find people he hasn't
# met yet. `email` is the first address; `emails` all of them.
class Contact < ApplicationRecord
  belongs_to :google_account

  before_save { self.search_text = Contact.fold([ name, organization, *emails ].compact.join(" ")) }

  # "Inês" and "ines", "López" and "lopez" match each other.
  def self.fold(text) = I18n.transliterate(text.to_s).downcase
end
