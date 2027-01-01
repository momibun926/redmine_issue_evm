require File.expand_path("evm_functional_test_helper", __dir__)

# The steps of the scenarios: move the clock, update the issues, check the page.
module EvmScenarioSteps
  # Issue statuses of the fixtures
  CLOSED = 5
  OPEN = 1

  private

  # The project of the stories, with its plan made on 01-05
  def make_story_project
    @project = Project.create!(name: "EVM story", identifier: "evm-story", is_public: false,
                               enabled_module_names: %w[issue_tracking time_tracking Issuevm],
                               tracker_ids: [1])
    Member.create!(project: @project, user_id: 2, role_ids: [1])
    Role.find(1).add_permission!(*EvmFunctionalTestSupport::PLUGIN_PERMISSIONS)
    @request.session[:user_id] = 2
    create_evm_setting
    on(5) do
      @a = create_scenario_issue(@project, "A", [day(5), day(9)], 40)
      @b = create_scenario_issue(@project, "B", [day(12), day(16)], 40)
    end
  end

  def day(number)
    Date.new(2026, 1, number)
  end

  # Runs the block at noon of a day of January 2026.
  def on(number, &)
    travel_to(Time.utc(2026, 1, number, 12), &)
  end

  # Updates an issue as a user does, with a journal. The issue is read again, so
  # that each update has a journal of its own.
  def update_issue(issue, attributes)
    current = Issue.find(issue.id)
    current.init_journal(User.find(2))
    current.attributes = attributes
    current.save!
  end

  def spend(issue, number, hours)
    create_time_entry(issue, day(number), hours)
  end

  def finish_issue_a
    spend(@a, 9, 40)
    update_issue(@a, status_id: CLOSED, done_ratio: 100)
  end

  # A baseline of the issues as they are now
  def take_baseline(subject)
    plans = @project.issues.reload.order(:id).map do |issue|
      [issue, issue.start_date, issue.due_date, issue.estimated_hours]
    end
    create_baseline(subject, Time.current, plans)
  end

  def show(number, baseline = nil)
    get :index, params: { project_id: @project.id, basis_date: day(number).to_s,
                          evmbaseline_id: baseline&.id }.compact
    assert_response :success
  end

  def assert_values(number, baseline: nil, **expected)
    show(number, baseline)
    actual = controller_ivar(:report_param).slice(*expected.keys)
    assert_equal expected.transform_values(&:to_f), actual, "basis date #{day(number)}"
  end

  # The colors of SV, CV, SPI, CPI and CR in the table of the EVM values (an
  # indicator that cannot be calculated has none).
  def assert_judgements(number, **expected)
    show(number)
    row = css_select("table.evm-indicator-table tr")[2]
    actual = row.css("td[class^=evm-cell]").pluck("class")
    assert_equal expected.values.map { |state| "evm-cell-#{state}" }, actual, "basis date #{day(number)}"
  end
end

# The basic stories. They run twice, without and with a baseline, and the values
# are the same: the class gives #freeze_plan, which is called once the plan is made.
module EvmBasicScenarios
  include EvmScenarioSteps

  # Story 1: on schedule, then behind and over budget, then finished.
  def test_the_values_and_the_judgements_follow_the_progress_of_the_work
    on(5) { freeze_plan }
    start_as_planned
    fall_behind_and_over_budget
    finish_late
  end

  # Story 3: an issue is closed, reopened and closed again.
  def test_reopening_an_issue_takes_its_earned_value_back_from_that_day
    on(5) { freeze_plan }
    on(6) { update_issue(@a, done_ratio: 50) }
    on(7) do
      update_issue(@a, status_id: CLOSED, done_ratio: 100)
      assert_values 7, bac: 80, pv: 24, ev: 40, ac: 0
    end

    on(8) do
      # reopened, the done ratio as it was: all is still earned
      update_issue(@a, status_id: OPEN)
      assert_values 8, bac: 80, pv: 32, ev: 40, ac: 0
      # rework: the done ratio is lowered to 70% (28h)
      update_issue(@a, done_ratio: 70)
      assert_values 8, bac: 80, pv: 32, ev: 28, ac: 0
      assert_values 7, bac: 80, pv: 24, ev: 40, ac: 0
    end

    on(9) do
      update_issue(@a, status_id: CLOSED, done_ratio: 100)
      assert_values 9, bac: 80, pv: 40, ev: 40, ac: 0
      assert_values 8, bac: 80, pv: 32, ev: 28, ac: 0
    end
  end

  # Story 3: the done ratio is lowered.
  def test_lowering_the_done_ratio_lowers_the_earned_value_from_that_day
    on(5) { freeze_plan }
    on(6) { update_issue(@a, done_ratio: 80) }
    on(8) do
      update_issue(@a, done_ratio: 50)
      assert_values 8, bac: 80, pv: 32, ev: 20, ac: 0
      assert_values 7, bac: 80, pv: 24, ev: 32, ac: 0
    end
  end

  # Story 3: parent and child issues. The hours are those of the children.
  def test_a_parent_issue_does_not_count_the_hours_of_its_children_again
    parent = child = nil
    on(5) do
      parent = create_scenario_issue(@project, "Parent", [day(5), day(9)], nil)
      # A (40h) becomes a child, with another child of 10h
      update_issue(@a, parent_issue_id: parent.id)
      child = create_scenario_issue(@project, "Child", [day(5), day(9)], 10, parent_issue_id: parent.id)
      freeze_plan
      # BAC = 40 + 10 + B 40
      assert_values 5, bac: 90, pv: 10, ev: 0, ac: 0
    end

    on(7) do
      update_issue(child, status_id: CLOSED, done_ratio: 100)
      # the done ratio of the parent is derived from the children; it earns nothing itself
      assert_operator Issue.find(parent.id).done_ratio, :>, 0
      assert_values 7, bac: 90, pv: 30, ev: 10, ac: 0
    end
  end

  private

  # Story 1: the first days of A, as planned.
  def start_as_planned
    on(5) do
      # nothing done yet: CPI and CR cannot be calculated (AC 0)
      assert_values 5, bac: 80, pv: 8, ev: 0, ac: 0
      assert_judgements 5, sv: :good, cv: :good, spi: :late
    end

    on(6) do
      spend(@a, 5, 8)
      spend(@a, 6, 8)
      update_issue(@a, done_ratio: 40)
      # as planned: 40h x 40% = 16h
      assert_values 6, bac: 80, pv: 16, ev: 16, ac: 16
      assert_judgements 6, sv: :good, cv: :good, spi: :good, cpi: :good, cr: :good
    end
  end

  # Story 1: A does not get on.
  def fall_behind_and_over_budget
    on(7) do
      spend(@a, 7, 8)
      update_issue(@a, done_ratio: 50)
      update_issue(@a, done_ratio: 55)
      # SPI = CPI = 22 / 24 = 0.92, CR = 0.92 x 0.92 = 0.85
      assert_values 7, bac: 80, pv: 24, ev: 22, ac: 24
      assert_judgements 7, sv: :good, cv: :good, spi: :caution, cpi: :caution, cr: :late
    end

    on(9) do
      spend(@a, 8, 8)
      spend(@a, 9, 8)
      update_issue(@a, done_ratio: 60)
      # SV = 24 - 40 = -16, CV = 24 - 40 = -16, SPI = CPI = 0.6
      assert_values 9, bac: 80, pv: 40, ev: 24, ac: 40
      assert_judgements 9, sv: :late, cv: :late, spi: :late, cpi: :late, cr: :late
    end
  end

  # Story 1: A is finished, then B.
  def finish_late
    on(13) do
      spend(@a, 12, 8)
      update_issue(@a, status_id: CLOSED, done_ratio: 100)
      # A is finished late, B has not started: SPI = 40 / 56 = 0.71, CPI = 40 / 48 = 0.83
      assert_values 13, bac: 80, pv: 56, ev: 40, ac: 48
      assert_judgements 13, sv: :late, cv: :good, spi: :late, cpi: :late, cr: :late
    end

    on(16) do
      spend(@b, 16, 40)
      update_issue(@b, status_id: CLOSED, done_ratio: 100)
      # all done with 8h over: CPI = 80 / 88 = 0.91
      assert_values 16, bac: 80, pv: 80, ev: 80, ac: 88
      assert_judgements 16, sv: :good, cv: :good, spi: :good, cpi: :caution, cr: :caution

      # the past days keep the values they had on that day
      assert_values 7, bac: 80, pv: 24, ev: 22, ac: 24
      assert_values 9, bac: 80, pv: 40, ev: 24, ac: 40
    end
  end
end

# Story 3: an issue closed without 100% is reopened and closed again (the example
# of docs/*/calculation.md).
module EvmReopenScenarios
  include EvmScenarioSteps

  def test_reopening_an_issue_closed_below_100_percent_changes_the_past_values
    on(5) { freeze_plan }
    on(6) { update_issue(@a, done_ratio: 50) }
    on(7) do
      update_issue(@a, status_id: CLOSED)
      assert_values 7, bac: 80, pv: 24, ev: 40, ac: 0
    end

    on(8) do
      # what the closing earned is gone, on the day of the close too
      update_issue(@a, status_id: OPEN)
      assert_values 7, bac: 80, pv: 24, ev: 20, ac: 0
    end

    on(9) do
      # closed again: the closed date is this one now
      update_issue(@a, status_id: CLOSED)
      assert_values 7, bac: 80, pv: 24, ev: 20, ac: 0
      assert_values 9, bac: 80, pv: 40, ev: 40, ac: 0
    end
  end
end

# Scenarios of the main page while the issues change: the clock is moved to each
# day, the issues are updated as users update them (with their journals), and the
# values of the page are checked.
#
# Each story has two issues of 8h a day (January 2026, 01-05 is a Monday):
#
#   issue A  01-05 .. 01-09, 40h
#   issue B  01-12 .. 01-16, 40h
#
# The setting is that of #create_evm_setting: SPI, CPI and CR are late at 0.9 or
# below and need caution below 0.95; SV and CV are late at -16h or below and need
# caution below -8h.
class EvmsControllerStateChangeScenarioTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport
  include EvmScenarioSteps
  include EvmBasicScenarios
  include EvmReopenScenarios

  def setup
    make_story_project
  end

  # Story 2: the plan changes. Without a baseline, the plan is the issues as they are now.
  def test_without_a_baseline_the_plan_follows_the_changes_of_the_issues
    on(9) { finish_issue_a }

    on(12) do
      # C, 10h in the week of B (2h a day)
      @c = create_scenario_issue(@project, "C", [day(12), day(16)], 10)
      assert_values 12, bac: 90, pv: 50, ev: 40, ac: 40
    end

    on(13) do
      # B is postponed by a week: it is no longer planned on 01-12, a past day
      update_issue(@b, start_date: day(19), due_date: day(23))
      assert_values 13, bac: 90, pv: 44, ev: 40, ac: 40
      assert_values 12, bac: 90, pv: 42, ev: 40, ac: 40

      # the estimate of C is raised to 20h (4h a day)
      update_issue(@c, estimated_hours: 20)
      assert_values 13, bac: 100, pv: 48, ev: 40, ac: 40
    end

    on(14) do
      Issue.find(@c.id).destroy!
      assert_values 14, bac: 80, pv: 40, ev: 40, ac: 40
    end
  end

  # Story 2: the plan changes. With a baseline, the plan stays until a new one is made.
  def test_with_a_baseline_the_plan_stays_until_a_new_baseline_is_made
    first = on(5) { take_baseline("first") }
    on(9) { finish_issue_a }

    on(12) do
      @c = create_scenario_issue(@project, "C", [day(12), day(16)], 10)
      # C is not in the baseline
      assert_values 12, bac: 80, pv: 48, ev: 40, ac: 40
    end

    on(13) do
      update_issue(@b, start_date: day(19), due_date: day(23))
      update_issue(@c, estimated_hours: 20)
      assert_values 13, bac: 80, pv: 56, ev: 40, ac: 40
    end

    on(14) do
      take_baseline("second")
      # the new baseline (the latest is used): C is in it, B is in the next week
      assert_values 14, bac: 100, pv: 52, ev: 40, ac: 40
      # the first baseline can still be selected
      assert_values 14, baseline: first, bac: 80, pv: 64, ev: 40, ac: 40

      # an issue that is deleted stays in the plan of the baseline
      Issue.find(@c.id).destroy!
      assert_values 14, bac: 100, pv: 52, ev: 40, ac: 40
    end
  end

  # An issue of the baseline is counted in EV and AC without the dates of a plan now; one that
  # has left the project, or has been deleted, is in the plan only.
  def test_with_a_baseline_its_issues_count_without_their_dates
    on(5) { take_baseline("plan") }
    on(7) do
      spend(@a, 7, 8)
      update_issue(@a, done_ratio: 50)
    end

    on(9) do
      update_issue(@a, start_date: nil, due_date: nil)
      assert_values 9, bac: 80, pv: 40, ev: 20, ac: 8
      update_issue(@b, start_date: nil, due_date: nil)
      assert_values 9, bac: 80, pv: 40, ev: 20, ac: 8
      assert_not controller_ivar(:no_data)

      update_issue(@a, project_id: 1)
      assert_values 9, bac: 80, pv: 40, ev: 0, ac: 0
    end
  end

  private

  # Without a baseline there is nothing to freeze: the plan is the issues as they are.
  def freeze_plan; end
end

# The basic stories with a baseline. The values are those without a baseline: only
# the issues of the baseline count, with their dates and hours in the baseline.
class EvmsControllerBaselineStateChangeScenarioTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport
  include EvmScenarioSteps
  include EvmBasicScenarios
  include EvmReopenScenarios

  def setup
    make_story_project
  end

  private

  # Saves the baseline, then changes what must not count: the hours and the dates of
  # the issues, and an issue that is not in the baseline, with progress and spent time.
  def freeze_plan
    take_baseline("plan")
    update_issue(@a, estimated_hours: 60, due_date: day(23))
    update_issue(@b, start_date: day(19), due_date: day(23))
    other = create_scenario_issue(@project, "Not in the baseline", [day(5), day(9)], 10)
    update_issue(other, done_ratio: 50)
    spend(other, 5, 8)
  end
end
