require File.expand_path("evm_functional_test_helper", __dir__)

# The upper part of the main EVM page: the plan overview (cards of BAC, PV,
# EV, AC and the project period, the baseline variance band and its links).
#
# The scenario project (see EvmFunctionalTestSupport) on 2026-01-08:
# BAC 60h, PV 32h, EV 20h, AC 16h; issues due 2026-01-09 and 2026-01-16.
class EvmsControllerPlanOverviewTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
  end

  def test_the_cards_are_in_hours_with_the_days_below
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_response :success
    days = I18n.t(:label_day_plural)
    { bac: ["60 h", "7.5 #{days}"], pv: ["32 h", "4 #{days}"], ev: ["20 h", "2.5 #{days}"],
      ac: ["16 h", "2 #{days}"] }.each do |name, (value, sub)|
      assert_select ".evm-section-plan .evm-card.evm-card-#{name}" do
        assert_select ".evm-card-value", text: value
        assert_select ".evm-card-sub", text: /\A#{Regexp.escape(sub)}/
      end
    end
  end

  def test_the_cards_are_in_days_when_the_setting_says_so
    create_evm_setting(display_unit: "day")

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-card-bac .evm-card-value", text: "7.5 #{I18n.t(:label_day_plural)}"
    assert_select ".evm-card-bac .evm-card-sub", text: "60 h"
  end

  def test_the_ev_card_has_the_completion_rate
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-card-ev .evm-card-sub", text: /#{Regexp.escape(I18n.t(:label_completion_rate, value: 33.3))}/
  end

  def test_the_period_card_has_the_dates_and_the_target_issues
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-card-period" do
      assert_select ".evm-card-value", text: /#{Regexp.escape(format_date(Date.new(2026, 1, 5)))}/
      assert_select ".evm-card-sub", text: /#{Regexp.escape(I18n.t(:label_target_issues, target: 2, total: 2))}/
    end
  end

  def test_the_old_cards_of_the_basic_information_and_the_baseline_are_gone
    create_evm_setting
    create_latest_baseline

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-div-col-basic", 0
    assert_select ".evm-div-col-baseline", 0
  end

  def test_without_a_baseline_there_are_no_variance_badges
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-band .evm-badge", 0
  end

  def test_the_variance_band_tells_what_has_changed
    create_evm_setting
    create_latest_baseline

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-band" do
      assert_select ".evm-band-item", text: /latest/
      assert_select ".evm-badge-changed", 3
      assert_select "a", 0
    end
    assert_select ".evm-section-plan .evm-links a.evm-variance-link[href*=?]", "evmbaselinediffdetails",
                  text: /#{I18n.t(:more_difference_details)}/
  end

  def test_a_member_who_can_edit_baselines_gets_the_link_to_create_a_new_one
    create_evm_setting
    create_latest_baseline

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-section-plan .evm-links a.evm-new-baseline-link[href^=?]",
                  "/projects/#{@project.to_param}/evmbaselines/new?back_url="
  end

  def test_without_the_permission_to_edit_baselines_there_is_no_link_to_create_one
    Role.find(1).remove_permission!(:manage_evmbaselines)
    create_evm_setting
    create_latest_baseline

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-band"
    assert_select "a.evm-new-baseline-link", 0
  end

  # The link to create a baseline is there with or without a change; the
  # button "Create a new baseline" that was shown after a change is gone.
  def test_without_a_change_the_link_to_create_a_new_baseline_is_there_too
    create_evm_setting
    create_baseline("same", Time.utc(2026, 1, 3),
                    [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0],
                     [@issue2, Date.new(2026, 1, 12), Date.new(2026, 1, 16), 20.0]])

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-band .evm-badge-unchanged", 3
    assert_select ".evm-band .evm-badge-changed", 0
    assert_select ".evm-section-plan .evm-links a.evm-new-baseline-link", 1
  end

  def test_the_period_card_is_the_first
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    kinds = css_select(".evm-section-plan .evm-cards-plan > .evm-card").map { |card| card["class"][/evm-card-(\w+)/, 1] }
    assert_equal %w[period bac pv ev ac], kinds
  end

  # The links of the baselines are in the row of the link to the excluded issues, after it.
  def test_the_links_to_the_baselines_follow_the_excluded_issues
    create_evm_setting
    create_latest_baseline

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-section-plan .evm-links strong.evm-note:first-child", text: I18n.t(:label_review_plan)
    links = css_select(".evm-section-plan .evm-links a")
    assert_includes links[0]["href"], "evmexcludes"
    assert_includes links[1]["href"], "evmbaselinediffdetails"
    assert_equal "/projects/#{@project.to_param}/evmbaselines/new", URI.parse(links[2]["href"]).path
    assert_match(/#{I18n.t(:label_baseline_create)}/, links[2].text)
    assert_equal "/projects/#{@project.to_param}/evmbaselines", URI.parse(links[3]["href"]).path
    assert_match(/#{I18n.t(:label_nav_baseline_history)}/, links[3].text)
  end

  def test_without_a_baseline_the_band_says_so_and_links_to_the_baselines
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-band", 1 do
      assert_select ".evm-band-item", text: /#{I18n.t(:label_baseline_not_used)}/
      assert_select ".evm-badge", 0
    end
    assert_select ".evm-section-plan .evm-links" do
      assert_select "a.evm-baselines-link[href^=?]", "/projects/#{@project.to_param}/evmbaselines?"
      assert_select "a.evm-new-baseline-link[href^=?]", "/projects/#{@project.to_param}/evmbaselines/new?"
      assert_select "a.evm-variance-link", 0
    end
  end

  def test_without_a_baseline_and_the_permission_there_is_no_band
    Role.find(1).remove_permission!(:manage_evmbaselines, :view_evmbaselines)
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-band", 0
  end

  def test_the_explanation_of_the_section_is_a_tooltip
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-section-plan .evm-section-head span.evm-help[tabindex='0'][aria-label=?][data-tip=?]",
                  I18n.t(:text_section_plan), I18n.t(:text_section_plan)
    assert_select ".evm-section-head .evm-note", 0
  end

  def test_the_link_to_the_excluded_issues_is_below_the_cards
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-section-plan .evm-links a[href*=?]", "evmexcludes", text: /#{I18n.t(:label_nav_exclude)}/
  end

  private

  # 30h + 10h, due 2026-01-14: BAC, the due date and the schedule all differ.
  def create_latest_baseline
    create_baseline("latest", Time.utc(2026, 1, 3),
                    [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 30.0],
                     [@issue2, Date.new(2026, 1, 12), Date.new(2026, 1, 14), 10.0]])
  end

  def format_date(date)
    I18n.l(date)
  end
end
