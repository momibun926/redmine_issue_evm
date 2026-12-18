# Working days: which days count in the calculation of the plan (PV) and of the dates of the reports.
#
# The days of the week that are not working days are those set in Redmine
# (Administration > Settings > Issue tracking), the holidays are those of the
# region (holidays gem).
module EvmWorkingDays
  # Whether a date is a public holiday, for each [date, region]. Shared by every
  # object and thread of the process: the holidays do not depend on the user or
  # the project, and they change only with the holidays gem (a restart). It is
  # a few hundred small entries for each region.
  HOLIDAY_CACHE = Concurrent::Map.new

  # Forget the holidays that were looked up (the tests that replace Holidays.on need it).
  def self.clear_holiday_cache!
    HOLIDAY_CACHE.clear
  end

  # Working days between two dates.
  # When exclude_holiday is on, the non-working days of Redmine
  # (Administration > Settings > Issue tracking) and the public holidays of
  # the region (holidays gem) are left out; when no day is left, all the days
  # are working days.
  #
  # @param [Date] start_date start date of issue
  # @param [Date] end_date end date of issue
  # @param [Boolean] exclude_holiday leave out the non-working days and holidays?
  # @param [String] region region of the holidays
  # @return [Array] working days
  def working_days(start_date, end_date, exclude_holiday, region)
    issue_days = (start_date..end_date).to_a
    if exclude_holiday
      working_days = issue_days.reject { |e| evm_non_working_day?(e) || public_holiday?(e, region) }
      working_days.empty? ? issue_days : working_days
    else
      issue_days
    end
  end

  # Whether a date is one of the non-working days of the week set in Redmine.
  # Read the same way as Redmine::Utils::DateCalculation#non_working_week_days
  # (1 = Monday ... 7 = Sunday; all seven days set means none).
  #
  # @param [Date] date date
  # @return [Boolean] true if it is a non-working day
  def evm_non_working_day?(date)
    @evm_non_working_week_days ||= begin
      days = Setting.non_working_week_days
      days.is_a?(Array) && days.size < 7 ? days.map(&:to_i) : []
    end
    @evm_non_working_week_days.include?(date.cwday)
  end

  # Whether a date is a public holiday of the region (holidays gem). Each date
  # and region is looked up once for the whole process (see HOLIDAY_CACHE):
  # the calculations of a page make many objects that need the same days.
  #
  # @param [Date] date date
  # @param [String] region region of the holidays
  # @return [Boolean] true if it is a holiday
  def public_holiday?(date, region)
    HOLIDAY_CACHE.compute_if_absent([date, region]) { Holidays.on(date, region).present? }
  end
end
