lock "~> 3.19"

set :application, "calendar"
# Public repo: the server clones over HTTPS, no deploy key or agent needed.
set :repo_url, ENV.fetch("DEPLOY_REPO", "https://github.com/tostasqb/calendar.git")
set :deploy_to, ENV.fetch("DEPLOY_TO", "/opt/calendar")
set :keep_releases, 5

set :ssh_options, verify_host_key: :accept_new

set :rbenv_type, :user
set :rbenv_ruby, File.read(".ruby-version").strip.delete_prefix("ruby-")

# Secrets come from .env (dotenv), not Rails credentials. Ansible writes
# shared/.env; Capistrano links it into each release and systemd loads it as
# the EnvironmentFile.
append :linked_files, ".env"
append :linked_dirs, "log", "tmp/pids", "tmp/cache", "tmp/sockets", "storage"

namespace :deploy do
  after :publishing, "calendar:restart"
end
