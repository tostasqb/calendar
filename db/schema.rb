# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_09_100000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "alerts", force: :cascade do |t|
    t.string "body"
    t.datetime "created_at", null: false
    t.string "key", null: false
    t.string "kind", null: false
    t.datetime "read_at"
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.string "url"
    t.bigint "user_id", null: false
    t.index ["user_id", "created_at"], name: "index_alerts_on_user_id_and_created_at"
    t.index ["user_id", "key"], name: "index_alerts_on_user_id_and_key", unique: true
    t.index ["user_id"], name: "index_alerts_on_user_id"
  end

  create_table "booking_links", force: :cascade do |t|
    t.datetime "booked_at"
    t.bigint "calendar_id"
    t.datetime "cancelled_at"
    t.date "closes_on", null: false
    t.datetime "created_at", null: false
    t.integer "duration_minutes", null: false
    t.datetime "ends_at"
    t.string "google_event_id"
    t.string "guest_email"
    t.text "guest_message"
    t.string "guest_name"
    t.string "guest_time_zone"
    t.boolean "meet", default: true, null: false
    t.string "meet_url"
    t.text "notes"
    t.date "opens_on", null: false
    t.jsonb "other_guests", default: [], null: false
    t.datetime "starts_at"
    t.string "status", default: "open", null: false
    t.string "title", null: false
    t.string "token", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["calendar_id"], name: "index_booking_links_on_calendar_id"
    t.index ["status", "starts_at"], name: "index_booking_links_on_status_and_starts_at"
    t.index ["token"], name: "index_booking_links_on_token", unique: true
    t.index ["user_id"], name: "index_booking_links_on_user_id"
  end

  create_table "calendars", force: :cascade do |t|
    t.string "access_role"
    t.boolean "all_day_blocks", default: false, null: false
    t.boolean "blocks", default: true, null: false
    t.string "color"
    t.datetime "created_at", null: false
    t.string "custom_color"
    t.jsonb "default_reminders", default: [], null: false
    t.bigint "google_account_id", null: false
    t.string "google_id", null: false
    t.string "name", null: false
    t.boolean "notify", default: true, null: false
    t.boolean "primary", default: false, null: false
    t.boolean "shown", default: true, null: false
    t.string "sync_token"
    t.datetime "synced_at"
    t.datetime "updated_at", null: false
    t.index ["google_account_id", "google_id"], name: "index_calendars_on_google_account_id_and_google_id", unique: true
    t.index ["google_account_id"], name: "index_calendars_on_google_account_id"
  end

  create_table "contacts", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.jsonb "emails", default: [], null: false
    t.bigint "google_account_id", null: false
    t.string "name"
    t.string "organization"
    t.string "resource_name", null: false
    t.string "search_text", default: "", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_contacts_on_email"
    t.index ["google_account_id", "resource_name"], name: "index_contacts_on_google_account_id_and_resource_name", unique: true
    t.index ["google_account_id"], name: "index_contacts_on_google_account_id"
  end

  create_table "events", force: :cascade do |t|
    t.boolean "all_day", default: false, null: false
    t.jsonb "attendees", default: [], null: false
    t.bigint "booking_link_id"
    t.bigint "calendar_id", null: false
    t.datetime "created_at", null: false
    t.string "creator_email"
    t.text "description"
    t.datetime "ends_at", null: false
    t.string "google_id", null: false
    t.string "html_link"
    t.string "location"
    t.string "meet_url"
    t.boolean "mine", default: true, null: false
    t.string "organizer_email"
    t.string "organizer_name"
    t.string "recurring_event_id"
    t.jsonb "reminders"
    t.string "response_status"
    t.datetime "starts_at", null: false
    t.string "status", default: "confirmed", null: false
    t.string "title"
    t.boolean "transparent", default: false, null: false
    t.datetime "updated_at", null: false
    t.index ["booking_link_id"], name: "index_events_on_booking_link_id"
    t.index ["calendar_id", "google_id"], name: "index_events_on_calendar_id_and_google_id", unique: true
    t.index ["calendar_id"], name: "index_events_on_calendar_id"
    t.index ["starts_at", "ends_at"], name: "index_events_on_starts_at_and_ends_at"
  end

  create_table "google_accounts", force: :cascade do |t|
    t.text "access_token"
    t.datetime "access_token_expires_at"
    t.string "contacts_error"
    t.datetime "contacts_synced_at"
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.string "name"
    t.text "refresh_token"
    t.text "sync_error"
    t.datetime "synced_at"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["email"], name: "index_google_accounts_on_email", unique: true
    t.index ["user_id"], name: "index_google_accounts_on_user_id"
  end

  create_table "push_subscriptions", force: :cascade do |t|
    t.string "auth", null: false
    t.datetime "created_at", null: false
    t.string "endpoint", limit: 2048, null: false
    t.datetime "last_used_at"
    t.string "p256dh", null: false
    t.bigint "session_id", null: false
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.bigint "user_id", null: false
    t.index ["endpoint"], name: "index_push_subscriptions_on_endpoint", unique: true
    t.index ["session_id"], name: "index_push_subscriptions_on_session_id"
    t.index ["user_id"], name: "index_push_subscriptions_on_user_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "ip_address"
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "solid_queue_batch_executions", force: :cascade do |t|
    t.bigint "batch_id", null: false
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.index ["batch_id"], name: "index_solid_queue_batch_executions_on_batch_id"
    t.index ["job_id"], name: "index_solid_queue_batch_executions_on_job_id", unique: true
  end

  create_table "solid_queue_batches", force: :cascade do |t|
    t.string "active_job_batch_id"
    t.integer "completed_jobs", default: 0, null: false
    t.datetime "created_at", null: false
    t.string "description"
    t.datetime "enqueued_at"
    t.datetime "failed_at"
    t.integer "failed_jobs", default: 0, null: false
    t.datetime "finished_at"
    t.text "metadata"
    t.text "on_failure"
    t.text "on_finish"
    t.text "on_success"
    t.integer "total_jobs", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_batch_id"], name: "index_solid_queue_batches_on_active_job_batch_id", unique: true
    t.index ["finished_at"], name: "index_solid_queue_batches_on_finished_at"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.string "concurrency_key", null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "error"
    t.bigint "job_id", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "active_job_id"
    t.text "arguments"
    t.bigint "batch_id"
    t.string "class_name", null: false
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "finished_at"
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at"
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["batch_id"], name: "index_solid_queue_jobs_on_batch_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "hostname"
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.text "metadata"
    t.string "name", null: false
    t.integer "pid", null: false
    t.bigint "supervisor_id"
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.datetime "run_at", null: false
    t.string "task_key", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.text "arguments"
    t.string "class_name"
    t.string "command", limit: 2048
    t.datetime "created_at", null: false
    t.text "description"
    t.string "key", null: false
    t.integer "priority", default: 0
    t.string "queue_name"
    t.string "schedule", null: false
    t.boolean "static", default: true, null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.integer "value", default: 1, null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.integer "buffer_minutes", default: 10, null: false
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.boolean "link_meet", default: true, null: false
    t.integer "link_minutes", default: 30, null: false
    t.integer "link_window_days", default: 14, null: false
    t.integer "max_per_day", default: 3, null: false
    t.integer "min_notice_minutes", default: 720, null: false
    t.string "name", default: "", null: false
    t.boolean "notify_bookings", default: true, null: false
    t.boolean "notify_changes", default: true, null: false
    t.boolean "notify_invitations", default: true, null: false
    t.boolean "notify_reminders", default: true, null: false
    t.integer "open_days", default: 14, null: false
    t.boolean "open_page", default: false, null: false
    t.string "second_time_zone", default: "Madrid"
    t.bigint "target_calendar_id"
    t.string "time_zone", default: "Lisbon", null: false
    t.datetime "updated_at", null: false
    t.jsonb "working_hours", default: {}, null: false
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "alerts", "users"
  add_foreign_key "booking_links", "calendars", on_delete: :nullify
  add_foreign_key "booking_links", "users"
  add_foreign_key "calendars", "google_accounts"
  add_foreign_key "contacts", "google_accounts"
  add_foreign_key "events", "booking_links", on_delete: :nullify
  add_foreign_key "events", "calendars", on_delete: :cascade
  add_foreign_key "google_accounts", "users"
  add_foreign_key "push_subscriptions", "sessions", on_delete: :cascade
  add_foreign_key "push_subscriptions", "users"
  add_foreign_key "sessions", "users"
  add_foreign_key "solid_queue_batch_executions", "solid_queue_batches", column: "batch_id", on_delete: :cascade
  add_foreign_key "solid_queue_batch_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "users", "calendars", column: "target_calendar_id", on_delete: :nullify
end
