require File.expand_path("../test_helper", __dir__)
%w[evm_userope seeder].each { |name| require File.expand_path("../../tools/userope/#{name}", __dir__) }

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

  private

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
