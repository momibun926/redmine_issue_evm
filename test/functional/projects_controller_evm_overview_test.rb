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

  def test_the_box_is_not_shown_to_those_who_cannot_view_the_evm
    Role.find(1).remove_permission!(:view_evms)

    get :show, params: { id: @project.id }

    assert_response :success
    assert_nil evm_heading
    assert_select "table.evm-indicator-table", 0
  end

  def test_the_box_is_not_shown_without_the_module_of_the_plugin
    @project.disable_module!(:Issuevm)

    get :show, params: { id: @project.id }

    assert_response :success
    assert_nil evm_heading
  end

  def test_the_box_is_shown_in_a_closed_project
    @project.close

    get :show, params: { id: @project.id }

    assert_response :success
    assert evm_heading, "no heading EVM"
  end

  def test_ratios_that_cannot_be_calculated_are_dashes
    TimeEntry.where(project_id: @project.id).delete_all

    get :show, params: { id: @project.id }

    rows = css_select("div.issues.box table.evm-indicator-table tr").drop(1)
    last_cells = rows.map { |row| row.css("td").last.text }
    assert_equal ["-", "-"], last_cells
  end

  def test_ratios_have_two_decimals_and_the_cells_the_colors_of_the_main_page
    create_scenario_issue(@project, "Overview", [User.current.today - 10, User.current.today - 1], 40)

    get :show, params: { id: @project.id }

    rows = css_select("div.issues.box div.evm-page.evm-scheme-standard table.evm-indicator-table tr").drop(1)
    assert_equal 2, rows.size
    rows.each do |row|
      judged = row.css("td").to_a.last(4)
      judged.last(2).each { |cell| assert_match(/\A(\d+\.\d\d|-)\z/, cell.text) }
      # nothing is earned of a plan that is over: SV and SPI are late
      assert_equal(%w[evm-cell-late evm-cell-late], judged.values_at(0, 2).map { |cell| cell["class"] })
    end
  end

  def test_the_date_is_in_the_format_of_the_reader_and_no_baseline_is_none
    with_settings(date_format: "%d.%m.%Y") { get :show, params: { id: @project.id } }

    items = css_select("div.issues.box ul li").map { |li| li.text.squish }
    assert_includes items, "#{I18n.t(:indicator_table_header_date)}: #{User.current.today.strftime('%d.%m.%Y')}"
    assert_includes items, "#{I18n.t(:label_baseline)}: #{I18n.t(:label_baseline_none)}"
  end

  def test_without_an_evm_setting_the_box_says_so
    Evmsetting.where(project_id: @project.id).delete_all

    get :show, params: { id: @project.id }

    assert_response :success
    assert evm_heading, "no heading EVM"
    assert_select "div.issues.box p.nodata", text: I18n.t(:label_no_evm_setting)
    assert_select "table.evm-indicator-table", 0
  end

  private

  # The boxes of Redmine have a link of the same kind, so the heading of the EVM box is looked up.
  def evm_heading
    css_select("div.issues.box h3.icon").find { |h| h.text.strip == "EVM" }
  end
end
