require File.expand_path("evm_functional_test_helper", __dir__)

# The rows of the delays (SV card) and the overruns (CV card) that the totals
# can hide, on the main EVM page (see EvmHiddenRisks).
#
# The scenario project (see EvmFunctionalTestSupport) on 2026-01-08:
# SV -12h (caution with the default thresholds), CV +4h (good). Issue 1
# (40h) has started but is still New; no issue is over its estimate.
class EvmsControllerHiddenRisksTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
  end

  def test_the_sv_card_has_the_rows_of_the_delays
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_response :success
    sv, cv = css_select(".evm-section-status .evm-card").first(2)
    assert_equal(%w[overdue not_started], sv.css(".evm-risk").map { |row| row["data-risk"] })
    assert_equal(%w[overrun_closed overrun_open], cv.css(".evm-risk").map { |row| row["data-risk"] })
  end

  def test_a_row_has_the_count_and_the_hours
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "[data-risk=not_started] .evm-risk-name", text: I18n.t(:label_risk_not_started)
    assert_select "[data-risk=not_started] .evm-risk-amount", text: "#{I18n.t(:label_risk_count, count: 1)} 40 h"
  end

  def test_the_rows_without_issues_are_faint
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-risk-none[data-risk=?]", "overdue"
    assert_select ".evm-risk-none[data-risk=?]", "overrun_closed"
    assert_select ".evm-risk-none[data-risk=?]", "overrun_open"
  end

  def test_the_rows_are_plain_when_the_card_warns_already
    create_evm_setting # SV -12h: caution

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-card-caution .evm-risk[data-risk=?]", "not_started"
    assert_select ".evm-risk-alert", 0
  end

  def test_a_row_stands_out_when_the_card_looks_good
    create_evm_setting(threshold_sv: -20, caution_sv: -15) # SV -12h: good

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-card-good .evm-risk-alert[data-risk=?]", "not_started"
  end

  def test_the_hours_are_in_days_when_the_setting_says_so
    create_evm_setting(display_unit: "day")

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "[data-risk=not_started] .evm-risk-amount",
                  text: "#{I18n.t(:label_risk_count, count: 1)} 5 #{I18n.t(:label_day_plural)}"
  end
end
