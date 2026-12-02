require "spec_helper"
ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"
require "webmock/rspec"

Rails.root.glob("spec/support/**/*.rb").sort_by(&:to_s).each { |f| require f }

begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

RSpec.configure do |config|
  config.fixture_paths = [ Rails.root.join("spec/fixtures") ]
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!
  config.include FactoryBot::Syntax::Methods
  config.include ActiveSupport::Testing::TimeHelpers

  # Every spec runs on Tuesday 1 Dec 2026, 10:00 Lisbon, unless it says
  # otherwise: dates in expectations stay readable.
  config.around do |example|
    Time.use_zone("Lisbon") { travel_to(Time.zone.local(2026, 12, 1, 10, 0)) { example.run } }
  end

  # Time stands still in specs, so rate-limit counters would never expire.
  config.before { Guest::BookingsController::RATE_LIMITS.clear }
end
