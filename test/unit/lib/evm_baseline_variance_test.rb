require File.expand_path("evm_calculation_test_helper", __dir__)

# Unit tests for the amounts of the baseline variance (EvmBaselineVariance,
# lib/evm_baseline_variance.rb): how much BAC and the due date of the project have moved.
# (The working days it counts are tested in EvmWorkingDaysTest.)
class EvmBaselineVarianceTest < ActiveSupport::TestCase
  include EvmTestStubs

  # Host for the EvmBaselineVariance mixin (see EvmWorkingDaysTest).
  class Host
    include EvmBaselineVariance

    def l(key, *)
      key.to_s
    end
  end

  # Stand-ins for CalculatePv: only #bac, #due_date and #daily are read.
  FakePv = Struct.new(:bac, :due_date, :daily)
  FakeProjectEvm = Struct.new(:pv_actual, :pv_baseline)

  def setup
    @util = Host.new
  end

  # ---- baseline_variance_amounts -----------------------------------------

  def test_baseline_variance_amounts_is_empty_when_there_is_no_baseline
    actual = FakePv.new(10.0, Date.new(2026, 1, 5), {})

    assert_equal({}, @util.baseline_variance_amounts(FakeProjectEvm.new(actual, nil), 8, false, nil))
  end

  def test_baseline_variance_amounts_without_a_change
    daily = { Date.new(2026, 1, 1) => 2.0 }
    actual = FakePv.new(10.0, Date.new(2026, 1, 5), daily)
    baseline = FakePv.new(10.0, Date.new(2026, 1, 5), daily.dup)

    amounts = @util.baseline_variance_amounts(FakeProjectEvm.new(actual, baseline), 8, false, nil)

    assert_equal({ bac_hours: 0.0, bac_days: 0.0, bac_changed: false, due_date_days: 0, due_date_changed: false,
                   schedule_changed: false, changed: false }, amounts)
  end

  def test_baseline_variance_amounts_of_bac_in_hours_and_days
    actual = FakePv.new(60.0, Date.new(2026, 1, 5), {})
    baseline = FakePv.new(20.0, Date.new(2026, 1, 5), {})

    amounts = @util.baseline_variance_amounts(FakeProjectEvm.new(actual, baseline), 8, false, nil)

    assert_equal 40.0, amounts[:bac_hours]
    assert_equal 5.0, amounts[:bac_days]
  end

  def test_baseline_variance_amounts_of_a_smaller_bac_are_negative
    actual = FakePv.new(10.0, Date.new(2026, 1, 5), {})
    baseline = FakePv.new(30.0, Date.new(2026, 1, 5), {})

    amounts = @util.baseline_variance_amounts(FakeProjectEvm.new(actual, baseline), 7.5, false, nil)

    assert_equal(-20.0, amounts[:bac_hours])
    assert_equal(-2.7, amounts[:bac_days])
  end

  def test_baseline_variance_amounts_without_the_basis_hours_has_no_days
    actual = FakePv.new(60.0, Date.new(2026, 1, 5), {})
    baseline = FakePv.new(20.0, Date.new(2026, 1, 5), {})

    assert_nil @util.baseline_variance_amounts(FakeProjectEvm.new(actual, baseline), nil, false, nil)[:bac_days]
  end

  def test_baseline_variance_amounts_tells_a_changed_schedule
    actual = FakePv.new(10.0, Date.new(2026, 1, 5), { Date.new(2026, 1, 2) => 10.0 })
    baseline = FakePv.new(10.0, Date.new(2026, 1, 5), { Date.new(2026, 1, 1) => 10.0 })

    assert @util.baseline_variance_amounts(FakeProjectEvm.new(actual, baseline), 8, false, nil)[:schedule_changed]
  end

  # The issues of the two plans are added in another order
  def test_the_error_of_the_sum_of_the_hours_is_not_a_changed_schedule
    date = Date.new(2026, 1, 1)
    sums = [0.1 + 0.2 + 0.3, 0.3 + 0.2 + 0.1]
    assert_not_equal(*sums)

    assert_not schedule_changed(*sums.map { |hours| { date => hours } })
    assert schedule_changed({ date => 0.6 }, { date => 0.61 })
    assert schedule_changed({ date => 0.6 }, { date => 0.6, date + 1 => 0.1 })
  end

  # as the PV of the days: only the error of the sums is not a change
  def test_the_error_of_the_sum_of_the_bac_is_not_a_change
    actual = FakePv.new(0.1 + 0.2, Date.new(2026, 1, 5), {})
    baseline = FakePv.new(0.3, Date.new(2026, 1, 5), {})

    amounts = @util.baseline_variance_amounts(FakeProjectEvm.new(actual, baseline), 8, false, nil)

    assert_not amounts[:bac_changed]
    assert_not amounts[:changed]
  end

  def test_a_difference_of_the_bac_below_two_decimals_is_a_change
    actual = FakePv.new(10.004, Date.new(2026, 1, 5), {})
    baseline = FakePv.new(10.001, Date.new(2026, 1, 5), {})

    amounts = @util.baseline_variance_amounts(FakeProjectEvm.new(actual, baseline), 8, false, nil)

    assert amounts[:bac_changed]
    assert_equal [0.0, 0.0], amounts.values_at(:bac_hours, :bac_days)
  end

  def test_a_due_date_moved_only_over_the_weekend_is_a_change_of_0_working_days
    # Fri Jun 19 -> Sun Jun 21, 2026
    actual = FakePv.new(10.0, Date.new(2026, 6, 21), {})
    baseline = FakePv.new(10.0, Date.new(2026, 6, 19), {})

    amounts = @util.baseline_variance_amounts(FakeProjectEvm.new(actual, baseline), 8, true, :jp)

    assert_equal 0, amounts[:due_date_days]
    assert amounts[:due_date_changed]
    assert amounts[:changed]
  end

  def test_each_change_is_told_apart
    daily = { Date.new(2026, 1, 1) => 2.0 }
    actual = FakePv.new(20.0, Date.new(2026, 1, 5), daily)
    baseline = FakePv.new(10.0, Date.new(2026, 1, 5), daily.dup)

    amounts = @util.baseline_variance_amounts(FakeProjectEvm.new(actual, baseline), 8, false, nil)

    assert_equal [true, false, false, true],
                 amounts.values_at(:bac_changed, :due_date_changed, :schedule_changed, :changed)
  end

  # ---- due_date_variance_days ---------------------------------------------

  def test_a_later_due_date_is_positive_in_calendar_days
    # Fri Jun 19 -> Tue Jun 23, 2026: Sat, Sun, Mon, Tue
    assert_equal 4, @util.due_date_variance_days(Date.new(2026, 6, 23), Date.new(2026, 6, 19), false, nil)
  end

  def test_an_earlier_due_date_is_negative
    assert_equal(-4, @util.due_date_variance_days(Date.new(2026, 6, 19), Date.new(2026, 6, 23), false, nil))
  end

  def test_the_same_due_date_is_zero
    assert_equal 0, @util.due_date_variance_days(Date.new(2026, 6, 19), Date.new(2026, 6, 19), true, :jp)
  end

  def test_the_due_date_difference_counts_the_working_days_when_holidays_are_excluded
    # Fri Jun 19 -> Tue Jun 23, 2026: Mon and Tue (no public holiday in :jp)
    assert_equal 2, @util.due_date_variance_days(Date.new(2026, 6, 23), Date.new(2026, 6, 19), true, :jp)
  end

  def test_a_move_onto_the_weekend_is_zero_working_days
    # Fri Jun 19 -> Sun Jun 21, 2026
    assert_equal 0, @util.due_date_variance_days(Date.new(2026, 6, 21), Date.new(2026, 6, 19), true, :jp)
  end

  def test_the_due_date_difference_without_a_date_is_zero
    assert_equal 0, @util.due_date_variance_days(nil, Date.new(2026, 6, 19), false, nil)
  end

  private

  def schedule_changed(actual_daily, baseline_daily)
    plans = [actual_daily, baseline_daily].map { |daily| FakePv.new(0.6, Date.new(2026, 1, 5), daily) }
    @util.baseline_variance_amounts(FakeProjectEvm.new(*plans), 8, false, nil)[:schedule_changed]
  end
end
