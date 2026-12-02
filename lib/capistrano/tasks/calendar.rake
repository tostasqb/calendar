# The deploy user may sudo exactly these (deploy/ansible, app role).
namespace :calendar do
  desc "Restart Puma (and the Solid Queue supervisor inside it)"
  task :restart do
    on roles(:app) do
      execute :sudo, "systemctl", "restart", "calendar-puma"
    end
  end
end

# Production logs go to STDOUT, so they live in journald, not a file.
namespace :logs do
  desc "Production log: cap production logs:tail [LINES=200]"
  task :tail do
    on roles(:app) do
      execute :sudo, "journalctl", "-u", "calendar-puma", "-n", ENV.fetch("LINES", "200"), "--no-pager"
    end
  end
end
