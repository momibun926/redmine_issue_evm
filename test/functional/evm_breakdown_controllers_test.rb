require File.expand_path("evm_functional_test_helper", __dir__)

# The items of a breakdown page: rows of one table, or one by one with the charts.
module EvmBreakdownItemsContract
  # Without the charts the items are compared in one table, a row for each
  def test_several_selected_ids_are_the_rows_of_one_table
    first, second = selected_values

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_param => [second, first] }

    assert_select "table.evm-indicator-table", 1
    assert_select "p.evm-value-unit", 1
    assert_select "table.evm-indicator-table svg", 0
    names = css_select("table.evm-indicator-table td.evm-item-name").map(&:text)
    assert_equal 2, names.size
    [second, first].zip(names) { |id, name| assert_operator name, :end_with?, description_of(id) }
  end

  def test_several_selected_ids_have_a_table_and_a_chart_each_with_the_option
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_param => selected_values,
                          display_chart: "true" }

    assert_select "table.evm-indicator-table", 2
    assert_select "div[data-controller='evm-chart']", 2
  end
end

# The baseline of a breakdown page: it gives the plan (BAC and PV) of the issues of each item, as
# on the main page. The first selected value is the item of issue 1, the second that of issue 2.
module EvmBreakdownBaselineContract
  def test_without_baselines_the_page_says_none_and_offers_none
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_equal [ApplicationController.helpers.format_date(Date.new(2026, 1, 8)), I18n.t(:label_baseline_none)], shown_basis
    assert_select "select#baseline_id", 0
  end

  def test_without_a_setting_the_page_leads_to_the_new_setting
    Evmsetting.where(project_id: @project.id).delete_all

    get :index, params: { project_id: @project.id, selected_param => selected_values }

    assert_redirected_to "/projects/#{@project.to_param}/evmsettings/new"
  end

  # The baseline plans issue 1 with 30h until 01-08. Issue 2 was added after it.
  def test_the_latest_baseline_gives_the_plan_of_each_item
    create_plan("Old", 1, 10.0)
    create_plan("Latest", 2, 30.0)

    get_items

    assert_equal "Latest", shown_basis.last
    # EV: 50% of the 30h of the baseline (40h now)
    assert_equal([[30.0, 30.0, 15.0, 16.0], [0.0, 0.0, 0.0, 0.0]],
                 items.map { |evm| [evm.bac, evm.today_pv, evm.today_ev, evm.today_ac] })
    assert_nil items.last.today_spi
  end

  # The baseline holds the plan: an issue of it counts although it has no dates now.
  def test_an_issue_of_the_baseline_without_dates_stays_in_its_item
    create_plan("Latest", 2, 30.0)
    update_issue_columns(@issue1, start_date: nil, due_date: nil)

    get_items

    assert_equal([30.0, 30.0, 15.0, 16.0],
                 items.first.then { |evm| [evm.bac, evm.today_pv, evm.today_ev, evm.today_ac] })
  end

  # A page can have a hundred items: the spent time of each is not looked up with all the ids of the baseline
  def test_the_spent_time_of_an_item_is_read_with_the_issues_of_the_item_only
    baseline = create_plan("Latest", 1, 30.0)
    extra = (1..5).map { |id| EvmbaselineIssue.create!(evmbaseline_id: baseline.id, issue_id: 900_000 + id).issue_id }

    queries = sql_of { get_items }.grep(/SELECT SUM.*time_entries/m)

    assert_equal items.size, queries.size
    queries.each { |sql| extra.each { |id| assert_not_includes sql, id.to_s } }
  end

  def test_the_baseline_of_the_request_is_used_and_goes_along_with_the_links
    old = create_plan("Old", 1, 10.0)
    create_plan("Latest", 2, 30.0)

    get_items(baseline_id: old.id)

    assert_equal [10.0, 0.0], items.map(&:bac)
    assert_equal "Old", shown_basis.last
    assert_select "select#baseline_id option[selected]", text: "Old"
    assert_select "a[href*='evmincompletes'][href*='baseline_id=#{old.id}']"
  end

  # As on the main page: the issues now are the plan.
  def test_a_baseline_without_issues_is_not_the_plan
    create_baseline("Empty", Time.utc(2026, 1, 1), [])

    get_items

    assert_equal [40.0, 20.0], items.map(&:bac)
  end

  def test_a_baseline_of_another_project_is_not_found
    other = create_baseline("Other", Time.utc(2026, 1, 1), [], Project.find(1))

    get_items(baseline_id: other.id)

    assert_response :not_found
  end

  # Issue 2 (20h, closed on 01-14, 4h spent) is not in the baseline: the item has no work of the
  # plan, so all its values are 0. It is not finished either: there is no BAC to reach.
  def test_an_item_that_the_baseline_did_not_plan_has_no_values
    create_plan("Plan", 1, 30.0)

    get_items(basis_date: "2026-01-20", display_chart: "true")

    evm = items.last
    assert_equal [0.0, 0.0, 0.0, 0.0], [evm.bac, evm.today_pv, evm.today_ev, evm.today_ac]
    assert_nil evm.today_cpi
    assert_nil evm.finished_date
  end

  # The hours of a day are the load now (issue 1: 8h a day), not those of the baseline.
  def test_the_chart_has_the_baseline_and_the_hours_of_a_day_of_the_issues_now
    create_plan("Plan", 1, 30.0)

    get_items(display_chart: "true")

    data = controller_ivar(:evm_chart_data)[selected_values.first.to_s]
    index = data[:labels].index("2026-01-08")
    assert_equal([30.0, 32.0, 8.0], %i[pv_baseline pv_actual pv_daily].map { |kind| data[kind][index] })
  end

  # A request may repeat an id: it is calculated once
  def test_a_repeated_id_is_calculated_once
    id = selected_values.first
    # the first request also reads what later ones keep
    get_items(selected_param => [id])
    once = sql_of { get_items(selected_param => [id]) }.size

    assert_equal once, sql_of { get_items(selected_param => [id] * 5) }.size
  end

  private

  def create_plan(subject, day, hours)
    create_baseline(subject, Time.utc(2026, 1, day), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 8), hours]])
  end

  # The SQL that is run in the block, with the values bound to it
  def sql_of(&)
    queries = []
    record = lambda do |*, payload|
      queries << "#{payload[:sql]} #{Array(payload[:type_casted_binds]).inspect}"
    end
    ActiveSupport::Notifications.subscribed(record, "sql.active_record", &)
    queries
  end

  # The page with the two items
  def get_items(options = {})
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08",
                          selected_param => selected_values }.merge(options)
  end

  def items
    controller_ivar(:evm_data).values
  end

  # The basis date and the name of the baseline on top of the page
  def shown_basis
    css_select("h2 .evm-basis strong").map(&:text)
  end
end

# Contract shared by the four "EVM by assignee / version / tracker / parent
# issue" pages, which are all EvmBreakdownController#index. A test class
# including it defines:
#   selected_param      the request parameter holding the selected ids
#   selectable_ids      ids the page offers (in the scenario project)
#   selectable_option_ids  ids found in the page's selectable list
#   selected_values     ids sent in the request: [one id, another id]
#   description_of(id)  what the page shows as the EVM description
module EvmBreakdownContract
  def self.included(base)
    base.include EvmFunctionalTestSupport
    base.include EvmBreakdownBaselineContract
    base.include EvmBreakdownItemsContract
  end

  def setup
    sign_in_as_project_member
    create_evm_setting
    prepare_scenario
  end

  def test_without_a_selection_it_only_lists_the_selectable_options
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_response :success
    assert_equal({}, controller_ivar(:evm_data))
    assert_equal({}, controller_ivar(:evm_chart_data))
    assert_equal selectable_ids.sort, selectable_option_ids.sort
  end

  def test_one_selected_id_gets_its_own_evm_and_chart
    first, = selected_values

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_param => [first],
                          display_chart: true }

    assert_response :success
    assert_equal [first.to_s], controller_ivar(:evm_data).keys
    assert_equal [first.to_s], controller_ivar(:evm_chart_data).keys
    evm = controller_ivar(:evm_data)[first.to_s]
    assert_equal description_of(first), evm.description.to_s
    assert_equal Date.new(2026, 1, 8), evm.basis_date
    assert_equal ChartDataMaker.evm_chart_data(evm), controller_ivar(:evm_chart_data)[first.to_s]
  end

  def test_without_a_basis_date_the_evm_is_calculated_for_today
    first, = selected_values

    travel_to Time.utc(2026, 1, 8, 12, 0, 0) do
      get :index, params: { project_id: @project.id, selected_param => [first] }
    end

    assert_response :success
    assert_equal Date.new(2026, 1, 8), controller_ivar(:evm_data)[first.to_s].basis_date
    assert_equal Date.new(2026, 1, 8), controller_ivar(:cfg_param)[:basis_date]
  end

  def test_a_blank_basis_date_is_treated_as_today
    first, = selected_values

    travel_to Time.utc(2026, 1, 8, 12, 0, 0) do
      get :index, params: { project_id: @project.id, basis_date: "", selected_param => [first] }
    end

    assert_response :success
    assert_equal Date.new(2026, 1, 8), controller_ivar(:evm_data)[first.to_s].basis_date
  end

  def test_a_basis_date_that_is_not_a_date_is_treated_as_today
    first, = selected_values

    travel_to Time.utc(2026, 1, 8, 12, 0, 0) do
      get :index, params: { project_id: @project.id, basis_date: "abc", selected_param => [first] }
    end

    assert_response :success
    assert_equal Date.new(2026, 1, 8), controller_ivar(:evm_data)[first.to_s].basis_date
  end

  # The EVM chart is an option of the page, off by default, so that the tables
  # of the values are seen with little scrolling.
  def test_the_chart_is_not_shown_by_default
    first, = selected_values

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_param => [first] }

    assert_response :success
    assert_equal({}, controller_ivar(:evm_chart_data))
    assert_select "table.evm-indicator-table", 1
    assert_select "div[data-controller='evm-chart']", 0
    assert_select "input#display_chart[type=checkbox]:not([checked])", 1
  end

  def test_the_options_are_in_the_layout_of_redmine
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select "fieldset#options #list-definition > div", 3
    assert_select "#list-definition > div > div.field > label[for=#{selected_param}]"
    assert_select "#list-definition label.inline > input#display_chart"
  end

  def test_the_chart_is_shown_when_the_option_is_on
    first, = selected_values

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_param => [first],
                          display_chart: "true" }

    assert_select "div[data-controller='evm-chart']", 1
    assert_select "input#display_chart[type=checkbox][checked]", 1
  end

  def test_several_selected_ids_get_one_evm_each_in_the_order_selected
    first, second = selected_values

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_param => [second, first],
                          display_chart: true }

    assert_equal [second.to_s, first.to_s], controller_ivar(:evm_data).keys
    assert_equal [second.to_s, first.to_s], controller_ivar(:evm_chart_data).keys
  end

  # The basis date of the main page is passed on. The explanation of the terms is not here: it is
  # a dialog of the main page, where every value it explains is shown.
  def test_the_basis_date_is_passed_on_and_the_page_has_no_explanation
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_equal Date.new(2026, 1, 8), controller_ivar(:cfg_param)[:basis_date]
    assert_select "dialog.evm-explanation-dialog", 0
  end

  def test_a_user_who_is_not_a_member_is_denied
    @request.session[:user_id] = 3

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_response :forbidden
  end

  def test_a_member_without_the_view_permission_is_denied
    Role.find(1).remove_permission!(:view_evms)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_response :forbidden
  end

  private

  def prepare_scenario; end
end

class EvmassigneesControllerTest < Redmine::ControllerTest
  include EvmBreakdownContract

  def prepare_scenario
    update_issue_columns(@issue2, assigned_to_id: 3)
  end

  def selected_param
    :selected_assignee_id
  end

  def selectable_ids
    [2, 3]
  end

  def selectable_option_ids
    controller_ivar(:selectable_options).values
  end

  def selected_values
    [2, 3]
  end

  def description_of(id)
    User.find(id).to_s
  end

  def test_an_issue_without_an_assignee_is_selected_with_a_blank_id
    update_issue_columns(@issue2, assigned_to_id: nil)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_assignee_id: [""] }

    assert_response :success
    assert_equal [""], controller_ivar(:evm_data).keys
    assert_equal I18n.t(:no_assignee), controller_ivar(:evm_data)[""].description.to_s
    assert_equal 20.0, controller_ivar(:evm_data)[""].bac
  end

  def test_each_assignee_gets_the_evm_of_their_own_issues
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_assignee_id: %w[2 3] }

    assert_equal [40.0, 20.0], [controller_ivar(:evm_data)["2"].bac, controller_ivar(:evm_data)["3"].bac]
  end
end

class EvmversionsControllerTest < Redmine::ControllerTest
  include EvmBreakdownContract

  def prepare_scenario
    @version2 = Version.create!(project: @project, name: "Release 2", effective_date: Date.new(2026, 1, 30))
    update_issue_columns(@issue2, fixed_version_id: @version2.id)
  end

  def test_the_page_says_that_issues_without_a_version_are_in_no_item
    get :index, params: { project_id: @project.id }

    assert_select "p.evm-note", I18n.t(:text_version_breakdown_note)
  end

  def selected_param
    :selected_version_id
  end

  def selectable_ids
    [@issue1.fixed_version_id, @version2.id]
  end

  def selectable_option_ids
    controller_ivar(:selectable_options).map(&:fixed_version_id)
  end

  def selected_values
    [@issue1.fixed_version_id, @version2.id]
  end

  def description_of(id)
    "#{@project.name} #{Version.find(id).name}"
  end

  def test_each_version_gets_the_evm_of_its_own_issues
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08",
                          selected_version_id: [@issue1.fixed_version_id, @version2.id] }

    assert_equal [40.0, 20.0], controller_ivar(:evm_data).values.map(&:bac)
  end
end

class EvmtrackersControllerTest < Redmine::ControllerTest
  include EvmBreakdownContract

  def selected_param
    :selected_tracker_id
  end

  def selectable_ids
    [1, 2]
  end

  def selectable_option_ids
    controller_ivar(:selectable_options).map(&:tracker_id)
  end

  def selected_values
    [1, 2]
  end

  def description_of(id)
    Tracker.find(id).name
  end

  def test_each_tracker_gets_the_evm_of_its_own_issues
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_tracker_id: %w[1 2] }

    assert_equal [40.0, 20.0], controller_ivar(:evm_data).values.map(&:bac)
  end
end

class EvmparentissuesControllerTest < Redmine::ControllerTest
  include EvmBreakdownContract

  def prepare_scenario
    @parent1 = create_scenario_issue(@project, "Parent 1", [Date.new(2026, 1, 5), Date.new(2026, 1, 9)], nil)
    @parent2 = create_scenario_issue(@project, "Parent 2", [Date.new(2026, 1, 12), Date.new(2026, 1, 16)], nil)
    @issue1.reload.update!(parent_issue_id: @parent1.id)
    @issue2.reload.update!(parent_issue_id: @parent2.id)
  end

  def selected_param
    :selected_parent_issue_id
  end

  def selectable_ids
    [@parent1.id, @parent2.id]
  end

  def selectable_option_ids
    controller_ivar(:selectable_options).map(&:id)
  end

  def selected_values
    [@parent1.id, @parent2.id]
  end

  def description_of(id)
    Issue.find(id).subject
  end

  def test_the_names_of_the_table_are_links_to_the_parent_issues
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", selected_param => selected_values }

    links = css_select("table.evm-indicator-table td.evm-item-name a").pluck("href")
    assert_equal selected_values.map { |id| "/issues/#{id}" }, links
  end

  def test_each_parent_gets_the_evm_of_its_descendants
    get :index, params: { project_id: @project.id, basis_date: "2026-01-08",
                          selected_parent_issue_id: [@parent1.id, @parent2.id] }

    assert_equal [@parent1.id.to_s, @parent2.id.to_s], controller_ivar(:evm_data).keys
    assert_equal([40.0, 20.0], controller_ivar(:evm_data).values.map(&:bac))
  end
end
