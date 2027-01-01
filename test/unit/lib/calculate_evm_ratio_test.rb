require File.expand_path("evm_calculation_test_helper", __dir__)

# The ratios, ES and the completion rate are calculated from PV, EV and AC before they are
# rounded for display.
class CalculateEvmRatioTest < ActiveSupport::TestCase
  include EvmCalculationBuilder

  # 0.32h planned for one day, 0.24h earned: in days both are shown as 0.0
  def test_the_ratios_are_the_same_in_hours_and_in_days
    evm = build(0.32, 75, { Date.new(2026, 1, 5) => 0.32 })

    assert_equal [0.0, 0.0], [evm.today_pv(8), evm.today_ev(8)]
    assert_equal [0.75, 0.75, 0.56], [evm.today_spi, evm.today_cpi, evm.today_cr]
    assert_equal [0.75, 0.75, 0.56], [evm.today_spi(8), evm.today_cpi(8), evm.today_cr(8)]
  end

  # PV 3.333.. on the first of three days: 3.0 / 3.333.. is 0.9, not 3.0 / 3.3
  def test_spi_is_calculated_from_pv_as_it_is
    evm = build(10.0, 30, {}, due_date: Date.new(2026, 1, 7))

    assert_equal 0.9, evm.today_spi
  end

  # 0.1 + 0.2 spent of a BAC of 0.3 leaves no budget, not a tiny one
  def test_tcpi_is_nil_when_ac_reaches_bac_but_for_the_error_of_the_sum
    evm = build(0.3, 0, { Date.new(2026, 1, 4) => 0.1, Date.new(2026, 1, 5) => 0.2 })

    assert_nil evm.tcpi
  end

  # EV 0.25h is 0.3h when rounded: ES is read from the EV as it is (0.25h / 0.5h per day)
  def test_es_is_calculated_from_the_ev_before_rounding
    evm = build_evm([january_issue(2.5, ratio: 10)], Date.new(2026, 1, 6))

    assert_equal 0.5, evm.today_es
  end

  # 0.24h of 0.32h: rounded values would give 66.7% in hours and 0.0% in days
  def test_the_completion_rate_is_the_same_in_hours_and_days
    evm = build_evm([january_issue(0.24, ratio: 100), january_issue(0.08)], Date.new(2026, 1, 6))

    assert_equal [75.0, 75.0], [evm.complete_ev, evm.complete_ev(8)]
  end

  # the second issue starts after the due date of its version: it earns EV, and is not in BAC
  def test_tcpi_is_nil_when_ev_is_over_bac
    unplanned = january_issue(2.0, ratio: 100)
    unplanned.start_date = Date.new(2026, 2, 2)

    evm = build_evm([january_issue(10.0, ratio: 100), unplanned], Date.new(2026, 1, 6))

    assert_equal [10.0, 12.0], [evm.bac, evm.today_ev]
    assert_nil evm.tcpi
  end

  # BAC 1000h, EV 40h, AC 350h: CPI is 0.114..., shown as 0.11. ETC is 960h * 350 / 40.
  def test_etc_eac_and_vac_are_calculated_from_cpi_before_rounding
    evm = build(1000.0, 4, { Date.new(2026, 1, 5) => 350.0 })

    assert_equal [8400.0, 8750.0, -7750.0], [evm.etc, evm.eac, evm.vac]
    assert_equal [1050.0, 1093.8, -968.8], [evm.etc(8), evm.eac(8), evm.vac(8)]
  end

  # PV 10.04h, EV 10.04h, AC 9.96h: CV is 0.08h, not 10.0 - 10.0
  def test_sv_and_cv_are_calculated_from_the_values_before_rounding
    evm = build(10.04, 100, { Date.new(2026, 1, 5) => 9.96 })

    assert_equal [0.0, 0.1], [evm.today_sv, evm.today_cv]
  end

  # EV 10h, AC 10.04h: CV is -0.04h, shown as 0.0 and not as -0.0
  def test_a_small_negative_variance_is_not_shown_as_minus_zero
    evm = build(10.0, 100, { Date.new(2026, 1, 5) => 10.04 })

    assert_equal "0.0", evm.today_cv.to_s
  end

  # 5% of a five-day plan earned after three days: ES 0.25 day is shown as 0.3, and TPI is
  # 0.25 / 3 = 0.08, not 0.3 / 3 = 0.1
  def test_tpi_is_calculated_from_es_before_rounding
    evm = build_evm([january_issue(10.0, ratio: 5)], Date.new(2026, 1, 7))

    assert_equal [0.3, 0.08], [evm.today_es, evm.today_tpi]
  end

  # 9.96 h are 1.245 days: 1.2 as in the tables, not the 1.3 of the 10.0 h that are shown
  def test_the_values_not_rounded_give_the_days_of_the_tables
    evm = build_evm([january_issue(9.96)], Date.new(2026, 1, 9))

    assert_in_delta 9.96, evm.unrounded(:bac)
    assert_equal 1.2, evm.today_pv(8)
    report = ProjectEvmreport.new
    report.assign_evm_hours({ "pv" => evm.unrounded(:pv).to_s }, { display_unit: "day", working_hours: 8 })

    assert_equal 1.2, report.evm_pv
  end

  private

  def build(hours, done_ratio, costs, due_date: Date.new(2026, 1, 5))
    journals = [FakeJournal.new(Time.utc(2026, 1, 5, 1), done_ratio)]
    issue = FakeIssue.new(Date.new(2026, 1, 5), due_date, hours, done_ratio, nil, false, journals)
    build_evm([issue], Date.new(2026, 1, 5), costs)
  end
end
