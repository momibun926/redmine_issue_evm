require File.expand_path("evm_functional_test_helper", __dir__)

# The link to the CSV of the main page carries the status date and the baseline of the page.
class EvmsControllerCsvLinkTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  tests EvmsController

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_the_csv_link_is_of_the_status_date_and_the_baseline_on_the_page
    old = create_baseline("old", Time.utc(2026, 1, 1), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 30.0]])
    create_baseline("latest", Time.utc(2026, 1, 3), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", evmbaseline_id: old.id }

    href = css_select("p.other-formats a.csv").first["href"]
    assert_equal({ "basis_date" => "2026-01-08", "evmbaseline_id" => old.id.to_s },
                 Rack::Utils.parse_query(URI.parse(href).query))
  end

  # The link is seen whichever tab is selected: it is after the tabs, not in one of them.
  def test_the_csv_link_is_at_the_end_of_the_page_and_not_in_a_tab
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-page > p.other-formats a.csv", 1
    assert_select ".tab-wrap p.other-formats", 0
  end
end
