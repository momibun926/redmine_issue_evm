# Load the Redmine helper
# (Redmine root/plugins/redmine_issue_evm/test -> Redmine root/test/test_helper)
require File.expand_path("../../../test/test_helper", __dir__)

# The times of the records of the tests are written in UTC, and the dates that the tests
# expect are those of UTC. A user without a time zone dates a record in the time zone of the
# machine (User#time_to_date and #today), so that one is set to UTC too: the results do not
# depend on where the tests run. A test of a time zone sets the time zone of its user.
ENV["TZ"] = "UTC"

# Redmine builds the notification mail of every issue that a test creates or changes, which took
# about half of the time of the tests, and no test of the plugin reads a mail. The notifications
# are turned off before each test of this folder (not of Redmine or of other plugins that run in
# the same process). A test of a mail sets Setting.notified_events itself.
ActiveSupport::TestCase.setup do
  Setting.notified_events = [] if method(name).source_location.first.start_with?(File.dirname(__FILE__))
end
