# The whole domain (docs/plan.md § 3). One person uses this app, so there is
# no tenant scoping beyond user_id.
class CreateCoreSchema < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :name, null: false, default: ""
      t.string :email, null: false
      t.string :time_zone, null: false, default: "Lisbon"
      # The second clock on the week ("MAD"): where many guests are.
      t.string :second_time_zone, default: "Madrid"
      # Bookable hours by weekday (Ruby wday as a string key), each a list of
      # [start, end] minutes after midnight: {"1" => [[600, 750], [900, 1080]]}.
      t.jsonb :working_hours, null: false, default: {}
      t.integer :buffer_minutes, null: false, default: 10
      t.integer :min_notice_minutes, null: false, default: 720
      t.integer :max_per_day, null: false, default: 3
      t.bigint :target_calendar_id
      t.timestamps
      t.index :email, unique: true
    end

    create_table :sessions do |t|
      t.references :user, null: false, foreign_key: true
      t.string :user_agent
      t.string :ip_address
      t.timestamps
    end

    create_table :google_accounts do |t|
      t.references :user, null: false, foreign_key: true
      t.string :email, null: false
      t.string :name
      t.text :refresh_token
      t.text :access_token
      t.datetime :access_token_expires_at
      t.datetime :synced_at
      t.text :sync_error
      t.timestamps
      t.index :email, unique: true
    end

    create_table :calendars do |t|
      t.references :google_account, null: false, foreign_key: true
      t.string :google_id, null: false
      t.string :name, null: false
      t.string :color
      t.string :access_role
      t.boolean :primary, null: false, default: false
      t.boolean :shown, null: false, default: true
      t.boolean :blocks, null: false, default: true
      t.boolean :all_day_blocks, null: false, default: false
      t.string :sync_token
      t.datetime :synced_at
      t.timestamps
      t.index %i[google_account_id google_id], unique: true
    end
    add_foreign_key :users, :calendars, column: :target_calendar_id, on_delete: :nullify

    create_table :booking_links do |t|
      t.references :user, null: false, foreign_key: true
      t.references :calendar, foreign_key: { on_delete: :nullify }
      t.string :token, null: false
      t.string :title, null: false
      t.integer :duration_minutes, null: false
      t.text :notes
      t.string :guest_name
      t.string :guest_email
      t.date :opens_on, null: false
      t.date :closes_on, null: false
      t.boolean :meet, null: false, default: true
      t.string :status, null: false, default: "open"
      t.datetime :starts_at
      t.datetime :ends_at
      t.string :guest_time_zone
      t.text :guest_message
      t.string :google_event_id
      t.string :meet_url
      t.datetime :booked_at
      t.datetime :cancelled_at
      t.timestamps
      t.index :token, unique: true
      t.index %i[status starts_at]
    end

    create_table :events do |t|
      t.references :calendar, null: false, foreign_key: { on_delete: :cascade }
      t.references :booking_link, foreign_key: { on_delete: :nullify }
      t.string :google_id, null: false
      t.string :status, null: false, default: "confirmed"
      t.string :title
      t.datetime :starts_at, null: false
      t.datetime :ends_at, null: false
      t.boolean :all_day, null: false, default: false
      # "Show me as Free" in Google: never blocks.
      t.boolean :transparent, null: false, default: false
      t.string :html_link
      t.string :meet_url
      t.timestamps
      t.index %i[calendar_id google_id], unique: true
      t.index %i[starts_at ends_at]
    end
  end
end
