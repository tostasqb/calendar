# The host comes from DEPLOY_HOST in your local .env (an SSH-reachable name
# or address); the deploy user is the one Ansible's preflight checks for.
server ENV.fetch("DEPLOY_HOST"), user: ENV.fetch("DEPLOY_USER", "deploy"), roles: %w[app web db]

set :stage, :production
set :rails_env, :production
set :branch, ENV.fetch("BRANCH", "main")
