require File.expand_path("../functional/evm_functional_test_helper", __dir__)

# The issue lists of the plugin's pages are updated as the issue list of Redmine:
# check boxes, the context menu of Redmine, and back to the same page.
class EvmIssueListBulkUpdateTest < Redmine::IntegrationTest
  include EvmFunctionalTestSupport

  def setup
    @project = create_evm_scenario_project
    Role.find(1).add_permission!(*EvmFunctionalTestSupport::PLUGIN_PERMISSIONS)
    create_evm_setting
    log_user("jsmith", "jsmith")
  end

  def test_every_page_with_issue_lists_has_one_form_for_the_context_menu
    create_parent_with_child("Parent", 10)
    create_scenario_issue(@project, "No dates", [nil, nil], 1)
    create_time_entry(@issue1, Date.new(2026, 1, 8), 30)

    issue_list_pages.each do |page, path|
      get path

      assert_response :success, page
      assert_select "form[data-cm-url=?]", "/issues/context_menu", { count: 1 }, page
      assert_select "form[data-cm-url] input[type=hidden][name=back_url][value=?]", path, { count: 1 }, page
      rows = css_select("form[data-cm-url] table.issue tbody tr.hascontextmenu")
      assert_not_empty rows, page
      rows.each do |row|
        id = row["id"].delete_prefix("issue-")
        assert row.at_css("td.checkbox input[type=checkbox][name='ids[]'][value='#{id}']"), page
        assert row.at_css("td.buttons a.js-contextmenu"), page
      end
      css_select("form[data-cm-url] table.issue").each do |table|
        assert table.at_css("thead th.checkbox input.toggle-selection"), page
      end
    end
  end

  # The pages load the script and the style sheet of the context menu of Redmine.
  def test_the_pages_load_the_context_menu_of_redmine
    get issue_list_pages[:incompletes]

    assert_select "head script[src*=?]", "context_menu"
    assert_select "head link[href*=?]", "context_menu"
  end

  def test_the_issues_of_two_lists_are_updated_together_and_the_page_comes_back
    other = create_scenario_issue(@project, "Not started", [Date.new(2026, 1, 19), Date.new(2026, 1, 30)], 5)
    path = issue_list_pages[:incompletes]
    ids = [@issue1.id, other.id]

    post "/issues/context_menu", params: { ids: ids, back_url: path }, xhr: true

    assert_response :success
    assert_select "a.icon-edit[href*=?]", "/issues/bulk_edit"
    # the changes of the menu carry the page to come back to
    assert_select "a[href*=?][href*=?]", "priority_id", "back_url=#{CGI.escape(path)}"

    post "/issues/bulk_update", params: { ids: ids, back_url: path, issue: { priority_id: 6 } }

    assert_redirected_to path
    assert_equal [6, 6], Issue.where(id: ids).pluck(:priority_id)
  end

  private

  # @return [Hash{Symbol => String}] page => path, for the pages with issue lists
  def issue_list_pages
    baseline = Evmbaseline.find_by(project_id: @project.id) ||
               create_baseline("Plan", Time.utc(2026, 1, 1),
                               [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 12), 40.0]])
    base = "/projects/#{@project.identifier}"
    { excludes: "#{base}/evmexcludes",
      incompletes: "#{base}/evmincompletes?basis_date=2026-01-20",
      overruns: "#{base}/evmoverruns?basis_date=2026-01-20",
      parent_hours: "#{base}/evmparenthours",
      baseline_variance: "#{base}/evmbaselinediffdetails?baseline_id=#{baseline.id}" }
  end
end
