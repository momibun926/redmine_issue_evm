require File.expand_path("../test_helper", __dir__)
%w[evm_userope seeder full_seeder].each { |name| require File.expand_path("../../tools/userope/#{name}", __dir__) }

# The data for checking the screens (tools/userope).
class UseropeSeederTest < ActiveSupport::TestCase
  fixtures :users, :email_addresses, :roles, :issue_statuses, :trackers, :workflows, :enumerations

  # A Tuesday: the range is 2026-12-15 to 2026-12-29
  TODAY = Date.new(2026, 12, 22)

  def setup
    @project = EvmUserope::Seeder.new(today: TODAY).run
    @issues = Issue.where(project_id: @project.id)
    @work = @issues.where.not(estimated_hours: nil)
  end

  # One test for the data: making it takes long
  def test_the_data_of_the_day
    assert_counts
    assert_periods
    assert_first_days_closed
  end

  def test_running_again_makes_the_project_anew_and_cleanup_deletes_it
    again = EvmUserope::Seeder.new(today: TODAY).run

    assert_not_equal @project.id, again.id
    assert_equal 105, Issue.where(project_id: again.id).count
    assert_not Issue.exists?(project_id: @project.id)

    EvmUserope.cleanup!

    assert_nil EvmUserope.project
    assert_not User.exists?(["login LIKE ?", "evm-userope-user-%"])
    assert_not Tracker.exists?(["name LIKE ?", "Userope tracker %"])
  end

  def test_no_mail_is_composed_while_the_data_is_made
    Setting.notified_events = %w[issue_added issue_updated]
    adapter = Mailer::DeliveryJob.queue_adapter
    composed = 0
    count = ->(*) { composed += 1 }

    ActiveSupport::Notifications.subscribed(count, "process.action_mailer") do
      EvmUserope::Seeder.new(today: TODAY).run
      EvmUserope::FullSeeder.new(today: TODAY).run
    end

    assert_equal 0, composed
    assert_same adapter, Mailer::DeliveryJob.queue_adapter
  end

  # One test for the full data too
  def test_the_full_data_has_every_case
    full = EvmUserope::FullSeeder.new(today: TODAY, password: "userope-pass-1").run
    issues = Issue.where(project_id: full.id)

    assert_equal 105, @issues.count, "the other project is kept"
    assert_cases(issues)
    assert_baseline_changes(full, issues)
    assert_members(full)

    EvmUserope.cleanup!

    assert_nil EvmUserope.project(EvmUserope::FULL_PROJECT_IDENTIFIER)
    assert_not User.exists?(["login LIKE ?", "evm-userope-user-%"])
    assert_not Role.exists?(["name LIKE ?", "Userope role %"])
  end

  private

  def assert_cases(issues)
    assert_nil issues.find_by!(subject: "Excluded: no start date").start_date
    assert_equal 8, issues.find_by!(subject: "Parent 1").estimated_hours
    assert_equal 20, issues.find_by!(subject: "Over estimate: closed").spent_hours
    assert_predicate issues.find_by!(subject: "Over estimate: open").spent_hours, :positive?
    assert_predicate issues.open.where(done_ratio: 1..99).count, :positive?
    assert_operator Version.where(project_id: issues.first.project_id).map { |v| v.name.length }.max, :>, 50
  end

  def assert_baseline_changes(project, issues)
    baseline = Evmbaseline.latest_of(project)
    planned = baseline.evmbaselineIssues.index_by(&:issue_id)
    changed = issues.find_by!(subject: "Baseline: changed later")

    assert_not_equal planned[changed.id].due_date, changed.due_date
    assert planned.key?(issues.find_by!(subject: "Baseline: start date removed later").id)
    assert_not planned.key?(issues.find_by!(subject: "Baseline: added later").id)
  end

  def assert_members(project)
    assert User.try_to_login("evm-userope-user-view", "userope-pass-1")
    assert User.find_by!(login: "evm-userope-user-view").allowed_to?(:view_evmbaselines, project)
    assert_not User.find_by!(login: "evm-userope-user-tab").allowed_to?(:view_evmbaselines, project)
    assert_not User.find_by!(login: "evm-userope-user-noevm").allowed_to?(:view_evms, project)
    assert_not User.find_by!(login: "evm-userope-user-outsider").member_of?(project)
  end

  def assert_counts
    assert_equal 105, @issues.count
    assert_equal 100, @work.where(estimated_hours: 16).count
    assert_equal [10] * 5, @work.where.not(fixed_version_id: nil).group(:fixed_version_id).count.values
    assert_equal [5] * 5, @work.where.not(parent_id: nil).group(:parent_id).count.values
    assert_equal 25, @work.where(fixed_version_id: nil, parent_id: nil).count
    assert_equal 3, @work.distinct.count(:assigned_to_id)
    assert_equal 5, @work.distinct.count(:tracker_id)
    assert_equal 0, @issues.sum(:done_ratio)
  end

  # Two days, weekends too, within a week before and after the day
  def assert_periods
    assert_equal TODAY - 7, @issues.minimum(:start_date)
    assert_equal TODAY + 7, @issues.maximum(:due_date)
    @work.each do |issue|
      assert_equal issue.start_date + 1, issue.due_date, issue.subject
    end
    assert_includes(@work.map { |issue| issue.start_date.wday }, 6)
  end

  # The issues that start in the first six days, with their hours on the closed date
  def assert_first_days_closed
    first_days = @work.where(start_date: ...(TODAY - 1))

    assert_predicate first_days.count, :positive?
    assert_equal first_days.ids.sort, @work.open(false).ids.sort
    assert_equal first_days.ids.sort, TimeEntry.where(project_id: @project.id).pluck(:issue_id).sort
    first_days.each do |issue|
      assert_equal issue.due_date, issue.author.time_to_date(issue.closed_on)
      assert_equal [[issue.due_date, 16.0]], issue.time_entries.pluck(:spent_on, :hours)
    end
  end
end
