# Something he should hear about: a guest booked, moved or cancelled; an
# invitation came in; someone else added, moved or cancelled an event; a
# reminder before an event; a new event on top of a booked call.
#
#   Alert.notify(user, "invitation", key: "invitation:abc", title: "…", body: "…", url: "/e/abc")
#
# Kept as a row (the app's list of notifications) and pushed to every device
# he turned notifications on for. The key makes it once only: the same event
# arrives through every account that can see it, and syncs repeat.
class Alert < ApplicationRecord
  # Which of his switches (Settings › Notifications) lets each kind through.
  KINDS = {
    "booked" => :notify_bookings, "rebooked" => :notify_bookings, "guest_cancelled" => :notify_bookings,
    "guest_declined" => :notify_bookings, "conflict" => :notify_bookings,
    "invitation" => :notify_invitations, "reply" => :notify_invitations,
    "added" => :notify_changes, "moved" => :notify_changes, "cancelled" => :notify_changes,
    "reminder" => :notify_reminders,
    "test" => nil
  }.freeze

  belongs_to :user

  validates :kind, inclusion: { in: KINDS.keys }

  scope :recent, -> { order(created_at: :desc) }
  scope :unread, -> { where(read_at: nil) }

  def self.notify(user, kind, key:, title:, body: nil, url: nil)
    toggle = KINDS.fetch(kind)
    return if toggle && !user.public_send(toggle)

    # ON CONFLICT DO NOTHING, not create + rescue: this runs inside the sync's
    # transaction, which a unique violation would abort.
    now = Time.current
    inserted = insert({ user_id: user.id, kind:, key:, title: title.truncate(120), body: body&.truncate(240), url:, created_at: now, updated_at: now },
      unique_by: %i[user_id key], returning: %i[id])
    return if inserted.rows.empty? # already said

    alert = find(inserted.rows.first.first)
    PushDeliveryJob.perform_later(alert) if PushKeys.configured? && user.push_subscriptions.exists?
    alert
  end

  def reminder? = kind == "reminder"
end
