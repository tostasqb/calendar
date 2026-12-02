# Capistrano deploys the app (releases + current symlink + rollback).
# Provisioning is Ansible's job, see deploy/ansible. Puma is a host systemd
# service restarted via a sudo task, not managed by Capistrano.
require "dotenv/load" # DEPLOY_HOST lives in your local .env

require "capistrano/setup"
require "capistrano/deploy"

require "capistrano/scm/git"
install_plugin Capistrano::SCM::Git

require "capistrano/rbenv"            # the server's rbenv Ruby
require "capistrano/bundler"          # bundle install into shared/bundle
require "capistrano/rails/assets"     # assets:precompile per release
require "capistrano/rails/migrations" # db:migrate on deploy

Dir.glob("lib/capistrano/tasks/*.rake").each { |r| import r }
