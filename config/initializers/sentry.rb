# Errors (web requests and jobs) go to Sentry in production, when
# SENTRY_DSN_KEY is set. No personal data: no cookies, IPs or request bodies
# (guests' names and emails stay here). Errors only, no performance tracing.
Sentry.init do |config|
  config.dsn = ENV["SENTRY_DSN_KEY"]
  config.enabled_environments = %w[production]
  config.send_default_pii = false
  config.traces_sample_rate = 0
  config.breadcrumbs_logger = [ :active_support_logger ]
  # Capistrano writes the deployed commit to REVISION.
  revision = Rails.root.join("REVISION")
  config.release = revision.read.strip if revision.exist?
end
