#!/bin/bash
set -e

# The socket file outlives the process it belonged to, so on `docker compose
# restart web` ssh-agent finds /tmp/agent.sock already there, refuses to bind,
# and `set -e` takes the container down with it. Clear the stale one first —
# without this, restarting the dev container is fatal every time.
rm -f /tmp/agent.sock
ssh-agent -a /tmp/agent.sock > /dev/null
ssh-add /root/.ssh/id_rsa 2>/dev/null || true

exec "$@"
