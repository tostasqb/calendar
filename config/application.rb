require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_mailer/railtie"
require "action_view/railtie"

Bundler.require(*Rails.groups)

module CalendarHub
  class Application < Rails::Application
    config.load_defaults 8.1
    config.autoload_lib(ignore: %w[assets tasks])
    config.generators.system_tests = nil

    # the owner's own UI is English. The guest's booking page speaks English,
    # Portuguese or Spanish, picked from their browser (GuestLocale).
    # rails-i18n calls European Portuguese plain `pt`.
    config.i18n.available_locales = %i[en pt es]
    config.i18n.default_locale = :en
    config.i18n.fallbacks = [ :en ]

    # Times are stored UTC. Requests run in the owner's zone (User#time_zone,
    # set per request); this is only the default.
    config.time_zone = "Lisbon"

    config.active_job.queue_adapter = :solid_queue
    config.solid_queue.clear_finished_jobs_after = 7.days

    # Google tokens are encrypted at rest. Keys come from ENV like every
    # other secret (no credentials file); dev and test derive throwaway ones.
    config.active_record.encryption.primary_key = ENV["AR_ENCRYPTION_PRIMARY_KEY"]
    config.active_record.encryption.deterministic_key = ENV["AR_ENCRYPTION_DETERMINISTIC_KEY"]
    config.active_record.encryption.key_derivation_salt = ENV["AR_ENCRYPTION_KEY_DERIVATION_SALT"]
  end
end
