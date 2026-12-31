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
      # no state of the project ("Work in progress" and so on)
      assert_select ".evm-card-sub", 1
    end
  end

  # On the right of the title of the page, also while the options are closed
  def test_the_basis_date_and_the_baseline_are_beside_the_title
    create_evm_setting
    create_latest_baseline

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    date = format_date(Date.new(2026, 1, 8))
    assert_equal ["#{I18n.t(:label_basis_date)}: #{date}", "#{I18n.t(:label_basis_baseline)}: latest"],
                 css_select(".evm-page h2 > .evm-basis > .evm-basis-item").map(&:text)
  end

  # The style sheet cuts a long name: all of it is in the title attribute
  def test_the_whole_name_of_the_baseline_is_in_the_title_attribute
    create_evm_setting
    name = "Re-plan after the change of the scope " * 5
    create_latest_baseline.update!(subject: name.strip)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_equal name.strip, css_select("h2 .evm-basis-baseline").first["title"]
  end

  def test_without_a_baseline_the_title_says_none
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-basis-baseline strong", text: I18n.t(:label_baseline_none)
  end

  def test_without_a_baseline_there_are_no_variance_badges
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-baseline-card .evm-badge", 0
  end

  def test_the_variance_card_tells_what_has_changed
    create_evm_setting
    create_latest_baseline

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-baseline-card" do
      assert_select ".evm-card-head", text: /latest/
      assert_select ".evm-badge-changed", 3
    end
    assert_select ".evm-baseline-items a.evm-variance-link[href*=?]", "evmbaselinediffdetails", 3
    assert_select ".evm-baseline-card .evm-card-links a.evm-variance-link", 0
  end

  def test_a_member_who_can_edit_baselines_gets_the_link_to_create_a_new_one
    create_evm_setting
    create_latest_baseline

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-baseline-card .evm-card-links a.evm-new-baseline-link[href^=?]",
                  "/projects/#{@project.to_param}/evmbaselines/new?back_url="
  end

  def test_without_the_permission_to_edit_baselines_there_is_no_link_to_create_one
    Role.find(1).remove_permission!(:manage_evmbaselines)
    create_evm_setting
    create_latest_baseline

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-baseline-card"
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

    assert_select ".evm-baseline-card .evm-badge-unchanged", 3
    assert_select ".evm-baseline-card .evm-badge-changed", 0
    assert_select "a.evm-variance-link", 0
    assert_select ".evm-baseline-card .evm-card-links a.evm-new-baseline-link", 1
  end

  def test_the_period_card_is_the_first
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    kinds = css_select(".evm-section-plan .evm-cards-plan > .evm-card").map { |card| card["class"][/evm-card-(\w+)/, 1] }
    assert_equal %w[period bac pv ev ac], kinds
  end

  # Each change and a new baseline are linked inside the card of the baseline; the history
  # follows the excluded issues in the row below.
  def test_the_links_to_the_baselines_are_in_the_card_and_after_the_excluded_issues
    create_evm_setting
    create_latest_baseline

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-section-plan .evm-links strong.evm-note:first-child", text: I18n.t(:label_review_plan)
    create = css_select(".evm-baseline-card .evm-card-links a").sole
    assert_equal "/projects/#{@project.to_param}/evmbaselines/new", URI.parse(create["href"]).path
    assert_equal I18n.t(:label_baseline_create), create.text
    links = css_select(".evm-section-plan .evm-links a")
    assert_equal 2, links.size
    assert_includes links[0]["href"], "evmexcludes"
    assert_equal "/projects/#{@project.to_param}/evmbaselines", URI.parse(links[1]["href"]).path
    assert_match(/#{I18n.t(:label_nav_baseline_history)}/, links[1].text)
  end

  def test_without_a_baseline_the_card_says_so_and_links_to_the_baselines
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-baseline-card", 1 do
      assert_select ".evm-baseline-items", text: /#{I18n.t(:label_baseline_not_used)}/
      assert_select ".evm-badge", 0
    end
    assert_select ".evm-section-plan .evm-links a.evm-baselines-link[href^=?]", "/projects/#{@project.to_param}/evmbaselines?"
    assert_select ".evm-baseline-card .evm-card-links a.evm-new-baseline-link[href^=?]",
                  "/projects/#{@project.to_param}/evmbaselines/new?"
    assert_select "a.evm-variance-link", 0
  end

  def test_without_a_baseline_and_the_permission_there_is_no_card
    Role.find(1).remove_permission!(:manage_evmbaselines, :view_evmbaselines)
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-baseline-card", 0
  end

  def test_the_explanation_of_the_section_opens_in_a_popover
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-section-plan .evm-section-head button.evm-help[type=button][popovertarget=evm-help-plan]"
    assert_select "#evm-help-plan[popover=auto]" do
      assert_select "p", text: I18n.t(:text_section_plan)
      assert_select "button.evm-help-close[popovertarget=evm-help-plan][popovertargetaction=hide]"
    end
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
