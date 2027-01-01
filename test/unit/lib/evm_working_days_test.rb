require File.expand_path("evm_calculation_test_helper", __dir__)

# Unit tests for EvmWorkingDays (lib/evm_working_days.rb): the working-day calculation shared
# by CalculatePv and the reports helper. (The amounts of the baseline variance
# are tested in EvmBaselineVarianceTest.)
class EvmWorkingDaysTest < ActiveSupport::TestCase
  include EvmTestStubs

  # Host for the EvmWorkingDays mixin. Not defined inside the test case: EvmWorkingDays is
  # mixed into plain classes (CalculatePv, EvmreportsHelper) in the plugin too.
  class Host
    include EvmWorkingDays
  end

  def setup
    @util = Host.new
    EvmWorkingDays.clear_holiday_cache!
  end

  # The holidays are kept for the process: what a test stubs must not stay for the others.
  def teardown
    EvmWorkingDays.clear_holiday_cache!
  end

  # ---- dates without holiday data ------------------------------------------

  # The holidays gem raises an error for these dates of jp.
  def test_a_date_without_holiday_data_is_not_a_holiday
    assert_equal false, @util.public_holiday?(Date.new(2206, 1, 1), :jp)
    assert_equal false, @util.public_holiday?(Date.new(1800, 1, 1), :jp)
    # Wed Jan 1 .. Fri Jan 3, 2206
    assert_equal 3, @util.working_days(Date.new(2206, 1, 1), Date.new(2206, 1, 3), true, :jp).length
  end

  # ---- working_days ------------------------------------------------------

  def test_working_days_includes_every_day_when_holidays_are_not_excluded
    # Mon Jun 15 .. Sun Jun 21, 2026 -- weekend days are kept
    days = @util.working_days(Date.new(2026, 6, 15), Date.new(2026, 6, 21), false, nil)

    assert_equal 7, days.length
    assert_equal Date.new(2026, 6, 15), days.first
    assert_equal Date.new(2026, 6, 21), days.last
  end

  def test_working_days_is_inclusive_of_both_ends_for_a_single_day
    days = @util.working_days(Date.new(2026, 6, 17), Date.new(2026, 6, 17), false, nil)

    assert_equal [Date.new(2026, 6, 17)], days
  end

  def test_working_days_drops_saturdays_and_sundays_when_holidays_are_excluded
    # Mon Jun 15 .. Sun Jun 21, 2026. Nothing in June is a public holiday in :jp,
    # so only the weekend is removed.
    days = @util.working_days(Date.new(2026, 6, 15), Date.new(2026, 6, 21), true, :jp)

    weekdays = (15..19).map { |d| Date.new(2026, 6, d) }
    assert_equal weekdays, days
    assert(days.none? { |d| d.saturday? || d.sunday? })
  end

  def test_working_days_falls_back_to_all_days_when_the_range_has_no_working_day
    # Sat Jun 20 .. Sun Jun 21: excluding the weekend would leave nothing, so
    # the full range is returned instead (a zero-length range would make
    # CalculatePv divide the estimate by zero days).
    days = @util.working_days(Date.new(2026, 6, 20), Date.new(2026, 6, 21), true, :jp)

    assert_equal [Date.new(2026, 6, 20), Date.new(2026, 6, 21)], days
  end

  def test_working_days_excludes_public_holidays_of_the_given_region
    # Christmas Day 2026 is a Friday. Depends on the holidays gem knowing it
    # for :us, so skip (rather than fail) if that data is not available.
    skip "holidays gem has no :us Christmas Day" unless Holidays.on(Date.new(2026, 12, 25), :us).any?

    days = @util.working_days(Date.new(2026, 12, 23), Date.new(2026, 12, 28), true, :us)

    assert_not_includes days, Date.new(2026, 12, 25)
    assert_includes days, Date.new(2026, 12, 23)
    assert_includes days, Date.new(2026, 12, 28)
    assert(days.none? { |d| d.saturday? || d.sunday? })
  end

  def test_public_holiday_looks_up_each_date_and_region_once
    new_years_day = Date.new(2026, 1, 1)
    calls = 0
    looked_up = lambda do |_date, region|
      calls += 1
      region == "jp" ? [{ name: "元日" }] : []
    end

    results = stub_method(Holidays, :on, looked_up) do
      [@util.public_holiday?(new_years_day, "jp"), @util.public_holiday?(new_years_day, "jp"),
       @util.public_holiday?(new_years_day, "us")]
    end

    assert_equal [true, true, false], results
    assert_equal 2, calls
  end

  def test_public_holiday_is_looked_up_once_for_all_the_objects
    new_years_day = Date.new(2026, 1, 1)
    calls = 0
    looked_up = lambda do |_date, _region|
      calls += 1
      [{ name: "元日" }]
    end

    stub_method(Holidays, :on, looked_up) do
      Array.new(3) { Host.new.public_holiday?(new_years_day, "jp") }
    end

    assert_equal 1, calls
  end

  def test_public_holiday_reads_the_holidays_gem
    assert @util.public_holiday?(Date.new(2026, 1, 12), "jp") # Coming of Age Day
    assert_not @util.public_holiday?(Date.new(2026, 1, 13), "jp")
  end

  # ---- non-working days of Redmine ---------------------------------------

  def test_working_days_follow_the_non_working_days_of_redmine
    # Mon Jun 15 .. Sun Jun 21, 2026, with only Sunday as a non-working day
    days = with_settings(non_working_week_days: %w[7]) do
      @util.working_days(Date.new(2026, 6, 15), Date.new(2026, 6, 21), true, :jp)
    end

    assert_equal (15..20).map { |d| Date.new(2026, 6, d) }, days
  end

  def test_working_days_with_friday_and_saturday_as_non_working_days
    days = with_settings(non_working_week_days: %w[5 6]) do
      @util.working_days(Date.new(2026, 6, 15), Date.new(2026, 6, 21), true, :jp)
    end

    assert_equal [15, 16, 17, 18, 21].map { |d| Date.new(2026, 6, d) }, days
  end

  def test_all_seven_non_working_days_mean_none_as_in_redmine
    days = with_settings(non_working_week_days: %w[1 2 3 4 5 6 7]) do
      @util.working_days(Date.new(2026, 6, 15), Date.new(2026, 6, 21), true, :jp)
    end

    assert_equal 7, days.length
  end

  def test_non_working_days_are_not_left_out_when_holidays_are_not_excluded
    days = with_settings(non_working_week_days: %w[7]) do
      @util.working_days(Date.new(2026, 6, 15), Date.new(2026, 6, 21), false, :jp)
    end

    assert_equal 7, days.length
  end
end
