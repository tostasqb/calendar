# A signed-in browser. The cookie lasts a year: the owner signs in once per device.
class Session < ApplicationRecord
  belongs_to :user
  has_many :push_subscriptions, dependent: :delete_all
end
