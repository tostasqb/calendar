FROM ruby:4.0.5-slim-bookworm

# chromium drives the Capybara/Cuprite system specs.
RUN apt-get update \
  && apt-get install -y --no-install-recommends build-essential git libpq-dev libyaml-dev postgresql-client procps openssh-client chromium \
  && rm -rf /var/lib/apt/lists/*

ENV BROWSER_PATH=/usr/bin/chromium

COPY bin/docker-entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]

WORKDIR /workspace
