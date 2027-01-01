require File.expand_path("evm_functional_test_helper", __dir__)

# Functional tests of EvmexcludesController#index: the issues left out of the
# EVM because they have no start date / due date.
class EvmexcludesControllerTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_lists_the_issues_that_are_not_used_for_the_evm
    no_dates = create_scenario_issue(@project, "No dates", [nil, nil], 5)
    no_due_date = create_scenario_issue(@project, "No due date", [Date.new(2026, 1, 5), nil], 5)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_response :success
    assert_equal [no_dates.id, no_due_date.id].sort, controller_ivar(:exclude_issues).map(&:id).sort
    assert_equal Date.new(2026, 1, 8), controller_ivar(:cfg_param)[:basis_date]
  end

  def test_without_a_basis_date_the_basis_date_is_today
    get :index, params: { project_id: @project.id }

    assert_equal User.current.time_to_date(Time.current), controller_ivar(:cfg_param)[:basis_date]
  end

  def test_an_issue_without_a_due_date_is_used_when_its_version_has_one
    version = Version.find_by!(project_id: @project.id, name: "Release 1")
    create_scenario_issue(@project, "Due date from the version", [Date.new(2026, 1, 5), nil], 5,
                          fixed_version: version)

    get :index, params: { project_id: @project.id }

    assert_empty controller_ivar(:exclude_issues)
  end

  def test_lists_nothing_when_every_issue_is_used
    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_empty controller_ivar(:exclude_issues)
  end

  def test_with_a_baseline_the_page_says_that_its_issues_still_count
    get :index, params: { project_id: @project.id }

    assert_select "p.evm-note", text: I18n.t(:text_excluded_in_baseline), count: 0

    create_baseline("Plan", Time.utc(2026, 1, 1), [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
    get :index, params: { project_id: @project.id }

    assert_select "p.evm-note", text: I18n.t(:text_excluded_in_baseline)
  end

  def test_a_user_who_is_not_a_member_is_denied
    @request.session[:user_id] = 3

    get :index, params: { project_id: @project.id }

    assert_response :forbidden
  end

  # ---- the "Back" link (back_url) -------------------------------------------

  def test_back_goes_to_the_main_page_and_is_named_after_it
    get :index, params: { project_id: @project.id }

    assert_select "a.icon-arrow-narrow-left[href^=?]", "/projects/#{@project.to_param}/evms"
    assert_link_icon back_label(:label_nav_main), "arrow-narrow-left"
  end

  def test_back_goes_to_the_page_it_was_opened_from_and_is_named_after_it
    from = "/projects/#{@project.to_param}/evmversions?basis_date=2026-01-08"

    get :index, params: { project_id: @project.id, back_url: from }

    assert_select "a.icon-arrow-narrow-left[href=?]", from
    assert_link_icon back_label(:label_nav_version), "arrow-narrow-left"
  end

  def test_back_ignores_an_address_of_another_site
    ["https://example.com/evms", "//example.com/evms", "/\\example.com", "javascript:alert(1)"].each do |from|
      get :index, params: { project_id: @project.id, back_url: from }

      assert_select "a.icon-arrow-narrow-left[href^=?]", "/projects/#{@project.to_param}/evms", 1, from
    end
  end

  def test_back_to_a_page_without_a_name_is_named_back
    get :index, params: { project_id: @project.id, back_url: "/issues" }

    assert_select "a.icon-arrow-narrow-left[href=?]", "/issues"
    assert_link_icon I18n.t(:button_back), "arrow-narrow-left"
  end

  def test_back_goes_to_the_main_page_with_the_baseline_of_the_request
    baseline = create_baseline("Old plan", Time.utc(2026, 1, 1), [])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", baseline_id: baseline.id }

    assert_select "a[href*=?]", "evmbaseline_id=#{baseline.id}"
  end

  def test_back_does_not_carry_a_baseline_of_another_project
    baseline = create_baseline("Plan", Time.utc(2026, 1, 1), [])
    baseline.update_columns(project_id: @project.id + 1000) # rubocop:disable Rails/SkipsModelValidations

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08", baseline_id: baseline.id }

    assert_response :success
    assert_select "a[href*=?]", "evmbaseline_id", count: 0
  end
end
