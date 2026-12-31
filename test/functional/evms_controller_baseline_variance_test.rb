require File.expand_path("evm_functional_test_helper", __dir__)

# The amounts of the baseline variance on the main EVM page: how much BAC and
# the due date of the project have moved from the baseline.
#
# The issues of the scenario project (see EvmFunctionalTestSupport):
# 40h + 20h, due 2026-01-09 and Fri 2026-01-16.
class EvmsControllerBaselineVarianceTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
  end

  # The latest baseline: 30h + 10h, due 2026-01-14. The issues: 40h + 20h, due 2026-01-16.
  def test_the_amounts_of_the_baseline_variance
    create_evm_setting
    create_baseline("latest", Time.utc(2026, 1, 3),
                    [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 30.0],
                     [@issue2, Date.new(2026, 1, 12), Date.new(2026, 1, 14), 10.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_equal({ bac_hours: 20.0, bac_days: 2.5, bac_changed: true, due_date_days: 2, due_date_changed: true,
                   schedule_changed: true, changed: true },
                 controller_ivar(:baseline_variance_amounts))
    days = I18n.t(:label_day_plural)
    assert_select ".evm-baseline-card .evm-baseline-item", text: /#{I18n.t(:indicator_bac)}.*\+20 h.*\(\+2\.5 #{days}\)/m
    assert_select ".evm-baseline-card .evm-baseline-item", text: /#{I18n.t(:indicator_due_date)}.*\+2 #{days}/m
  end

  def test_the_amount_of_bac_is_in_days_first_when_the_display_unit_is_day
    create_evm_setting(display_unit: "day")
    create_baseline("latest", Time.utc(2026, 1, 3), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-baseline-card .evm-baseline-item strong", text: "+2.5 #{I18n.t(:label_day_plural)}"
    assert_select ".evm-baseline-card .evm-baseline-item .evm-note", text: "(+20 h)"
  end

  # A change against the baseline needs correcting: the top line of the card has the color
  # of "late", and a warning icon is before the name, with a text for screen readers.
  def test_a_card_with_a_change_has_the_line_of_late_and_a_warning_icon
    create_evm_setting
    create_baseline("latest", Time.utc(2026, 1, 3),
                    [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 30.0],
                     [@issue2, Date.new(2026, 1, 12), Date.new(2026, 1, 16), 20.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-card.evm-baseline-card.evm-card-late", 1 do
      assert_select ".evm-card-head .evm-baseline-icon:first-child svg use[href$=?]", "#icon--warning"
      assert_select ".evm-baseline-icon .hidden-for-sighted", text: I18n.t(:label_baseline_changed_alert)
    end
  end

  def test_a_card_without_a_change_stays_plain
    create_evm_setting
    create_baseline("latest", Time.utc(2026, 1, 3),
                    [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0],
                     [@issue2, Date.new(2026, 1, 12), Date.new(2026, 1, 16), 20.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_equal false, controller_ivar(:baseline_variance_amounts)[:changed]
    assert_select ".evm-baseline-card", text: /#{I18n.t(:indicator_baseline_variance)}/
    assert_select ".evm-baseline-card.evm-card-late", 0
    assert_select ".evm-baseline-icon", 0
  end

  def test_the_amounts_of_the_baseline_variance_count_working_days_when_holidays_are_excluded
    # The issues are due Fri 2026-01-16, the baseline Mon 2026-01-19: one working day earlier
    # (Sat and Sun are not counted).
    create_evm_setting(exclude_holidays: true)
    create_baseline("latest", Time.utc(2026, 1, 3),
                    [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0],
                     [@issue2, Date.new(2026, 1, 12), Date.new(2026, 1, 19), 20.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    amounts = controller_ivar(:baseline_variance_amounts)
    assert_equal 0.0, amounts[:bac_hours]
    assert_equal(-1, amounts[:due_date_days])
  end
end
