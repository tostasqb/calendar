# The phone app: Web Push devices, the alerts it sends (kept, so they show
# in the app and none goes out twice), and the event fields alerts and the
# event page need (who organised it, his answer, reminders, place, notes).
class NotificationsAndEventDetails < ActiveRecord::Migration[8.1]
  def change
    create_table :push_subscriptions do |t|
      t.references :user, null: false, foreign_key: true
      t.references :session, null: false, foreign_key: { on_delete: :cascade }
      t.string :endpoint, null: false, limit: 2048
      t.string :p256dh, null: false
      t.string :auth, null: false
      t.string :user_agent
      t.datetime :last_used_at
      t.timestamps
    end
    add_index :push_subscriptions, :endpoint, unique: true

    create_table :alerts do |t|
      t.references :user, null: false, foreign_key: true
      t.string :kind, null: false
      t.string :key, null: false # one alert per key: shared calendars repeat events
      t.string :title, null: false
      t.string :body
      t.string :url
      t.datetime :read_at
      t.timestamps
    end
    add_index :alerts, %i[user_id key], unique: true
    add_index :alerts, %i[user_id created_at]

    change_table :users, bulk: true do |t|
      t.boolean :notify_bookings, null: false, default: true
      t.boolean :notify_invitations, null: false, default: true
      t.boolean :notify_changes, null: false, default: true
      t.boolean :notify_reminders, null: false, default: true
    end

    change_table :calendars, bulk: true do |t|
      t.boolean :notify, null: false, default: true
      t.jsonb :default_reminders, null: false, default: []
    end

    change_table :events, bulk: true do |t|
      t.text :description
      t.string :location
      t.string :organizer_email
      t.string :organizer_name
      t.string :creator_email
      t.boolean :mine, null: false, default: true # he (one of his accounts) made or organises it
      t.string :response_status                   # his answer, when he's invited
      t.jsonb :attendees, null: false, default: []
      t.jsonb :reminders                           # minutes before; nil = the calendar's defaults
      t.string :recurring_event_id
    end

    # Events already here lack the new fields: the next sync fetches every
    # calendar in full again (a full sync never alerts).
    up_only { execute "UPDATE calendars SET sync_token = NULL" }
    # Holidays, moon phases and other read-only feeds: shown, never alerting.
    up_only { execute "UPDATE calendars SET notify = false WHERE access_role NOT IN ('owner', 'writer')" }
  end
end
