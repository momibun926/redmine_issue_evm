require File.expand_path("evm_functional_test_helper", __dir__)

# Functional tests of EvmoverrunsController#index: the issues with more spent
# time until the basis date than their estimate, the two rows of the card of
# CV (EvmHiddenRisks): finished and not finished.
#
# The scenario project (see EvmFunctionalTestSupport):
#   issue 1  2026-01-05 .. 2026-01-09, 40h, open, 16h spent (01-06, 01-07)
#   issue 2  2026-01-12 .. 2026-01-16, 20h, closed on 2026-01-14, 4h spent
class EvmoverrunsControllerTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_lists_the_issues_over_their_estimate_finished_and_not
    create_time_entry(@issue1, Date.new(2026, 1, 8), 30) # 46h of 40h
    create_time_entry(@issue2, Date.new(2026, 1, 13), 20) # 24h of 20h

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_response :success
    assert_equal({ overrun_closed: [@issue2.id], overrun_open: [@issue1.id] }, listed_risk_issue_ids)
    assert_select "#evm-risk-overrun_open h4 .evm-count-late", text: I18n.t(:label_risk_count, count: 1)
  end

  def test_without_overruns_the_lists_are_empty
    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_equal({ overrun_closed: [], overrun_open: [] }, listed_risk_issue_ids)
    assert_select "p.nodata", 2
  end

  # The spent time until the basis date, after the estimated time and the EV.
  def test_the_list_has_the_spent_time_until_the_basis_date_after_the_estimate
    create_time_entry(@issue1, Date.new(2026, 1, 8), 30)
    create_time_entry(@issue1, Date.new(2026, 1, 21), 5) # after the basis date

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    headers = css_select("#evm-risk-overrun_open table.issue thead th").map(&:text)
    assert_equal [I18n.t(:field_estimated_hours), I18n.t(:label_ev_until_basis_date),
                  I18n.t(:label_spent_until_basis_date)], headers[-4, 3]
    cells = css_select("#evm-risk-overrun_open table.issue tbody tr td").map(&:text)
    assert_equal 15, cells.size
    assert_equal %w[40.0 20.0 46.0], cells[-4, 3]
  end

  def test_the_page_is_one_of_the_pages_to_switch_between
    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_select "div.contextual a.evm-current[aria-current=page][href^=?]", "/projects/#{@project.to_param}/evmoverruns"
    assert_select "#content > div.evm-page"
  end

  def test_without_the_view_permission_it_is_denied
    Role.find(1).remove_permission!(:view_evms)

    get :index, params: { project_id: @project.id }

    assert_response :forbidden
  end
end
