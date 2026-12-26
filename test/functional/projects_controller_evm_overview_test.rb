require File.expand_path("evm_functional_test_helper", __dir__)

# The EVM box on the overview page of a project (the hook view_projects_show_left) has an
# icon in front of its heading, in the style of the other boxes of the page.
class ProjectsControllerEvmOverviewTest < Redmine::ControllerTest
  tests ProjectsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_the_heading_of_the_evm_box_has_an_icon
    get :show, params: { id: @project.id }

    assert_response :success
    heading = css_select("div.issues.box h3.icon").find { |h| h.text.strip == "EVM" }
    assert heading, "no heading EVM"
    assert_equal "svg", heading.children.first.name
    assert_match(/#icon--issue\z/, heading.at("use")["href"])
  end

  def test_an_icon_at_the_right_of_the_heading_opens_the_evm_page
    get :show, params: { id: @project.id }

    link = evm_heading.css("a.icon-only.icon-zoom-in").sole
    assert_equal "/projects/#{@project.to_param}/evms", link["href"]
    assert_equal [I18n.t(:label_open_evm)] * 2, link.attributes.values_at("title", "aria-label").map(&:value)
    assert_match(/#icon--zoom-in\z/, link.at("use")["href"])
  end

  def test_the_icon_is_not_shown_to_those_who_cannot_view_the_evm
    Role.find(1).remove_permission!(:view_evms)

    get :show, params: { id: @project.id }

    assert_empty evm_heading.css("a.icon-zoom-in")
  end

  def test_ratios_that_cannot_be_calculated_are_dashes
    TimeEntry.where(project_id: @project.id).delete_all

    get :show, params: { id: @project.id }

    rows = css_select("div.issues.box table.evm-indicator-table tr").drop(1)
    last_cells = rows.map { |row| row.css("td").last.text }
    assert_equal ["-", "-"], last_cells
  end

  private

  # The boxes of Redmine have a link of the same kind, so the heading of the EVM box is looked up.
  def evm_heading
    css_select("div.issues.box h3.icon").find { |h| h.text.strip == "EVM" }
  end
end
