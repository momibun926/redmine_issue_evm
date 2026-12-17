require File.expand_path("evm_functional_test_helper", __dir__)

# Before anything is planned (PV 0), SPI, CPI and CR are 0.0 and SV and CV
# are 0: they tell nothing, so they are not judged (no color, no badge),
# not "late".
#
# The scenario project (see EvmFunctionalTestSupport): issue 1 from
# 2026-01-05 (tracker 1), issue 2 from 2026-01-12 (tracker 2).
class EvmsNotPlannedTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_the_cards_and_the_table_have_no_judgement_before_the_plan
    get :index, params: { project_id: @project.id, basis_date: "2026-01-02" }

    assert_response :success
    assert_select ".evm-section-status .evm-card", 5
    assert_select ".evm-section-status .evm-badge", 0
    assert_select ".evm-section-status .evm-card[class*=evm-card-good], .evm-section-status .evm-card[class*=evm-card-late]", 0
    assert_select "table.evm-indicator-table td[class^=evm-cell]", 0
  end

  def test_the_cards_are_judged_once_something_is_planned
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-section-status .evm-badge", 5
  end
end

class EvmtrackersNotPlannedTest < Redmine::ControllerTest
  tests EvmtrackersController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_an_item_with_nothing_planned_yet_has_no_colors
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_tracker_id: %w[1 2] }

    tables = css_select("table.evm-indicator-table")
    assert_equal 2, tables.size
    assert_equal 5, tables[0].css("td[class^=evm-cell]").size # tracker 1: planned from 01-05
    assert_equal 0, tables[1].css("td[class^=evm-cell]").size # tracker 2: from 01-12
  end
end
