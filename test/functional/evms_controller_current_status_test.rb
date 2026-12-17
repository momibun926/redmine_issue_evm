require File.expand_path("evm_functional_test_helper", __dir__)

# The middle part of the main EVM page: the status against the plan (cards of
# SV, CV, SPI, CPI and CR with their judgement, the links to find the causes).
#
# The scenario project (see EvmFunctionalTestSupport) on 2026-01-08:
# PV 32h, EV 20h, AC 16h, so SV -12h, CV +4h, SPI 0.63, CPI 1.25, CR 0.79.
class EvmsControllerCurrentStatusTest < Redmine::ControllerTest
  tests EvmsController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
  end

  def test_the_cards_have_the_judgement_of_the_default_thresholds
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_response :success
    { sv: :caution, cv: :good, spi: :late, cpi: :good, cr: :late }.each do |indicator, state|
      assert_select ".evm-section-status .evm-card.evm-card-#{state}", text: /#{indicator.upcase}/ do
        assert_select ".evm-badge-#{state}", text: I18n.t(:"label_state_#{EvmCardHelper::JUDGEMENT_WORDS[indicator]}_#{state}")
      end
    end
  end

  def test_the_values_of_the_cards
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    cards = css_select(".evm-section-status .evm-card")
    names = cards.map { |card| card.at(".evm-card-name").text }
    values = cards.map { |card| card.at(".evm-card-value").text }
    assert_equal %w[SV CV SPI CPI CR], names
    assert_equal ["-12 h", "4 h", "0.63", "1.25", "0.79"], values
    assert_equal "-1.5 #{I18n.t(:label_day_plural)}", cards[0].at(".evm-card-sub").text
    assert_equal I18n.t(:label_threshold_value, value: "0.90"), cards[2].at(".evm-card-sub").text
  end

  def test_the_thresholds_of_the_setting_change_the_judgement
    # SV -12h at or below -10h: late. CV +4h below 5h: caution. SPI 0.63 above 0.5: caution.
    # CPI 1.25: good. CR 0.79 above 0.7: caution.
    create_evm_setting(threshold_sv: -10, caution_cv: 5, threshold_spi: 0.5, threshold_cr: 0.7)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    states = css_select(".evm-section-status .evm-card").map { |card| card["class"][/evm-card-(good|caution|late)/, 1] }
    assert_equal %w[late caution caution good caution], states
  end

  def test_the_hours_are_in_days_when_the_setting_says_so
    create_evm_setting(display_unit: "day")

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    sv = css_select(".evm-section-status .evm-card").first
    assert_equal "-1.5 #{I18n.t(:label_day_plural)}", sv.at(".evm-card-value").text
    assert_equal "-12 h", sv.at(".evm-card-sub").text
  end

  def test_the_lead_of_the_links_is_bold
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-section-status .evm-links strong.evm-note", text: I18n.t(:label_find_causes)
  end

  def test_the_link_to_the_incomplete_issues_has_the_count_of_the_overdue_ones
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_equal 1, controller_ivar(:overdue_count)
    assert_select ".evm-section-status .evm-links a[href*=?]", "evmincompletes" do
      assert_select "span.evm-count-late", text: I18n.t(:label_overdue_count, count: 1)
    end
  end

  def test_without_overdue_issues_the_count_is_not_highlighted
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_equal 0, controller_ivar(:overdue_count)
    assert_select ".evm-section-status a[href*=?] span.evm-count", "evmincompletes",
                  text: I18n.t(:label_overdue_count, count: 0)
  end

  def test_the_links_to_the_breakdown_pages_have_the_counts
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    { evmversions: 1, evmassignees: 1, evmparentissues: 0, evmtrackers: 2 }.each do |controller, count|
      assert_select ".evm-section-status .evm-links a[href*=?] span.evm-count", controller.to_s, text: count.to_s
    end
  end

  def test_the_cards_of_the_counts_are_gone
    create_evm_setting

    get :index, params: { project_id: @project.id, basis_date: "2026-01-08" }

    assert_select ".evm-div-col-version, .evm-div-col-assignee, .evm-div-col-tracker", 0
  end
end
