require File.expand_path("evm_functional_test_helper", __dir__)

# Functional tests of EvmbaselinediffdetailsController#index: how the current
# plan differs from a baseline.
class EvmbaselinediffdetailsControllerTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
    @removed = create_scenario_issue(@project, "Removed later", [Date.new(2026, 1, 5), Date.new(2026, 1, 6)], 4)
    # In the baseline: issue 1 with other dates, issue "removed" as it is now, no issue 2.
    @baseline = create_baseline("baseline", Time.utc(2026, 1, 1),
                                [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 12), 40.0],
                                 [@removed, Date.new(2026, 1, 5), Date.new(2026, 1, 6), 4.0]])
    # The plan no longer includes it: it was moved to another project.
    update_issue_columns(@removed, project_id: 1)
  end

  def test_index_lists_modified_new_and_removed_issues
    get :index, params: { project_id: @project.id, baseline_id: @baseline.id }

    assert_response :success
    assert_equal [@issue1.id], controller_ivar(:modify_issues).map(&:id)
    assert_equal [@issue2.id], controller_ivar(:new_issues).map(&:id)
    assert_equal [@removed.id], controller_ivar(:remove_issues).map(&:id)
    assert_equal [@issue1.id, @removed.id].sort, controller_ivar(:baseline_issue).keys.sort
    assert_equal({ start_date: Date.new(2026, 1, 5), due_date: Date.new(2026, 1, 12), estimated_hours: 40.0 },
                 controller_ivar(:baseline_issue)[@issue1.id])
    assert_equal @baseline.id, controller_ivar(:cfg_param)[:baseline_id]
  end

  def test_a_removed_issue_is_not_listed_to_those_who_cannot_see_it
    other = Project.generate!(is_public: false)
    update_issue_columns(@removed, project_id: other.id)

    get :index, params: { project_id: @project.id, baseline_id: @baseline.id }

    assert_response :success
    assert_empty controller_ivar(:remove_issues)
    assert_not_includes response.body, @removed.subject
  end

  # It is still counted in EV and AC, so it is not removed.
  def test_an_issue_of_the_baseline_without_dates_is_modified_not_removed
    update_issue_columns(@issue1, start_date: nil, due_date: nil)

    get :index, params: { project_id: @project.id, baseline_id: @baseline.id }

    assert_includes controller_ivar(:modify_issues).map(&:id), @issue1.id
    assert_not_includes controller_ivar(:remove_issues).map(&:id), @issue1.id
  end

  def test_the_baseline_of_the_comparison_is_named_on_top_of_the_page
    get :index, params: { project_id: @project.id, baseline_id: @baseline.id }

    assert_select ".evm-basis-baseline strong", text: @baseline.subject
  end

  # The dates and the estimated hours of a modified issue read the same way: the baseline, then now.
  def test_a_modified_issue_shows_the_baseline_then_the_actual_plan
    changed = create_baseline("changed", Time.utc(2026, 1, 2),
                              [[@issue1, Date.new(2026, 1, 2), Date.new(2026, 1, 12), 30.0],
                               [@issue2, Date.new(2026, 1, 12), Date.new(2026, 1, 16), 20.0]])

    with_settings date_format: "%Y-%m-%d" do
      get :index, params: { project_id: @project.id, baseline_id: changed.id }
    end

    assert_select "tr#issue-#{@issue1.id} div.baseline_diff" do |cells|
      assert_equal ["2026-01-02 -> 2026-01-05", "2026-01-12 -> 2026-01-09", "30.0 -> 40.0"], cells.map(&:text)
    end
  end

  def test_the_basis_date_of_the_request_goes_to_the_back_link
    get :index, params: { project_id: @project.id, baseline_id: @baseline.id, basis_date: "2026-01-08" }

    assert_equal Date.new(2026, 1, 8), controller_ivar(:cfg_param)[:basis_date]
    assert_select "a.icon-arrow-narrow-left[href*=?]", "basis_date=2026-01-08"
  end

  def test_index_has_the_back_link_with_an_icon
    get :index, params: { project_id: @project.id, baseline_id: @baseline.id }

    assert_link_icon back_label(:label_nav_main), "arrow-narrow-left"
  end

  def test_an_issue_that_is_the_same_as_in_the_baseline_is_not_listed
    other = create_baseline("same", Time.utc(2026, 1, 2),
                            [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0],
                             [@issue2, Date.new(2026, 1, 12), Date.new(2026, 1, 16), 20.0]])

    get :index, params: { project_id: @project.id, baseline_id: other.id }

    assert_empty controller_ivar(:modify_issues)
    assert_empty controller_ivar(:new_issues)
    assert_empty controller_ivar(:remove_issues)
  end

  # The baseline holds the due date of the version for an issue without one.
  def test_an_issue_planned_on_the_date_of_its_version_is_not_modified
    update_issue_columns(@issue1, due_date: nil)
    same = create_baseline("version date", Time.utc(2026, 1, 2),
                           [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 16), 40.0]])

    get :index, params: { project_id: @project.id, baseline_id: same.id }

    assert_empty controller_ivar(:modify_issues)
  end

  def test_a_changed_date_of_the_version_is_shown_as_the_baseline_then_now
    update_issue_columns(@issue1, due_date: nil)
    changed = create_baseline("old version date", Time.utc(2026, 1, 2),
                              [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])

    with_settings date_format: "%Y-%m-%d" do
      get :index, params: { project_id: @project.id, baseline_id: changed.id }
    end

    assert_equal [@issue1.id], controller_ivar(:modify_issues).map(&:id)
    assert_equal ["2026-01-09 -> 2026-01-16"], css_select("tr#issue-#{@issue1.id} div.baseline_diff").map(&:text)
  end

  def test_the_date_of_the_version_is_not_marked_when_another_value_changed
    update_issue_columns(@issue1, due_date: nil)
    changed = create_baseline("other hours", Time.utc(2026, 1, 2),
                              [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 16), 30.0]])

    get :index, params: { project_id: @project.id, baseline_id: changed.id }

    assert_equal ["30.0 -> 40.0"], css_select("tr#issue-#{@issue1.id} div.baseline_diff").map(&:text)
  end

  def test_a_baseline_issue_that_was_deleted_is_left_out_of_the_removed_issues
    deleted = create_scenario_issue(@project, "Deleted later", [Date.new(2026, 1, 5), Date.new(2026, 1, 6)], 4)
    baseline = create_baseline("with deleted", Time.utc(2026, 1, 2),
                               [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0],
                                [deleted, Date.new(2026, 1, 5), Date.new(2026, 1, 6), 4.0],
                                [@removed, Date.new(2026, 1, 5), Date.new(2026, 1, 6), 4.0]])
    Issue.where(id: deleted.id).delete_all

    get :index, params: { project_id: @project.id, baseline_id: baseline.id }

    assert_response :success
    assert_equal [@removed.id], controller_ivar(:remove_issues).map(&:id)
  end

  def test_without_a_baseline_id_the_page_is_not_found
    get :index, params: { project_id: @project.id }

    assert_response :not_found
  end

  def test_a_blank_baseline_id_is_not_found
    get :index, params: { project_id: @project.id, baseline_id: "" }

    assert_response :not_found
  end

  def test_an_unknown_baseline_id_is_not_found
    get :index, params: { project_id: @project.id, baseline_id: Evmbaseline.maximum(:id).to_i + 1 }

    assert_response :not_found
  end

  def test_a_baseline_is_not_found_by_a_list_or_a_hash
    [[@baseline.id], { "0" => @baseline.id }].each do |id|
      get :index, params: { project_id: @project.id, baseline_id: id }

      assert_response :not_found, id.inspect
    end
  end

  def test_a_baseline_of_another_project_is_not_found
    other = create_baseline("other project", Time.utc(2026, 1, 2), [], Project.find(1))

    get :index, params: { project_id: @project.id, baseline_id: other.id }

    assert_response :not_found
  end

  def test_a_user_who_is_not_a_member_is_denied
    @request.session[:user_id] = 3

    get :index, params: { project_id: @project.id, baseline_id: @baseline.id }

    assert_response :forbidden
  end

  # ---- from the difference to the baselines ---------------------------------

  def test_it_links_to_a_new_baseline_and_to_the_baselines_and_they_come_back_here
    get :index, params: { project_id: @project.id, baseline_id: @baseline.id, basis_date: "2026-01-08" }

    { "evm-new-baseline-link" => "evmbaselines/new", "evm-baselines-link" => "evmbaselines" }.each do |css, path|
      link = css_select("a.#{css}").sole
      assert_equal "/projects/#{@project.to_param}/#{path}", URI.parse(link["href"]).path
      back = Rack::Utils.parse_query(URI.parse(link["href"]).query)["back_url"]
      assert_match(%r{\A/projects/[^/?]+/evmbaselinediffdetails\?.*baseline_id=#{@baseline.id}}, back)
    end
  end

  def test_the_links_are_at_the_top_right_with_their_icons
    get :index, params: { project_id: @project.id, baseline_id: @baseline.id }

    assert_select "div.contextual.evm-sub-actions a.icon-add.evm-new-baseline-link use[href$=?]", "#icon--add"
    assert_select "div.contextual.evm-sub-actions a.icon-list.evm-baselines-link use[href$=?]", "#icon--list"
  end

  def test_the_page_has_its_title_and_the_three_lists_below_it
    get :index, params: { project_id: @project.id, baseline_id: @baseline.id }

    assert_select "h3", text: I18n.t(:indicator_baseline_variance)
    assert_select "h4", 3
  end

  def test_without_the_permission_to_edit_baselines_it_links_to_the_baselines_only
    Role.find(1).remove_permission!(:manage_evmbaselines)

    get :index, params: { project_id: @project.id, baseline_id: @baseline.id }

    assert_select "a.evm-new-baseline-link", 0
    assert_select "a.evm-baselines-link", 1
  end

  def test_back_goes_to_the_page_it_was_opened_from
    from = "/projects/#{@project.to_param}/evms?basis_date=2026-01-20"

    get :index, params: { project_id: @project.id, baseline_id: @baseline.id, back_url: from }

    assert_select "a.icon-arrow-narrow-left[href=?]", from
    assert_link_icon back_label(:label_nav_main), "arrow-narrow-left"
  end
end
