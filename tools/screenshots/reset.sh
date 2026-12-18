#!/bin/bash
# Makes the database of the Redmine that the screenshots are taken from again, with the sample
# data, and starts the server. See tools/screenshots/README.md (it is not for a Redmine with
# data of your own: everything in the database is deleted).
set -e
cd "${REDMINE_ROOT:?set REDMINE_ROOT to the Redmine the screenshots are taken from}"
export RAILS_ENV=production BUNDLE_WITHOUT="development:test"
scripts="$(cd "$(dirname "$0")" && pwd)"

[ -f tmp/pids/server.pid ] && kill "$(cat tmp/pids/server.pid)" && sleep 2 || true
pkill -f puma || true
sleep 1
rm -f db/redmine.sqlite3* db/schema.rb
bundle exec rake db:migrate >/dev/null
REDMINE_LANG=en bundle exec rake redmine:load_default_data >/dev/null
bundle exec rake redmine:plugins:migrate >/dev/null
bundle exec rails runner "$scripts/sample_data.rb"
bundle exec rake assets:precompile >/dev/null
RAILS_SERVE_STATIC_FILES=1 bundle exec rails server -p 3000 -b 127.0.0.1 -d >/tmp/evm-screenshots-server.log 2>&1
sleep 8
curl -s -o /dev/null -w "login: %{http_code}\n" http://127.0.0.1:3000/login
