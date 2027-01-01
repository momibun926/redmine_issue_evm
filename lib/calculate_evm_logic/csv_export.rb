module CalculateEvmLogic
  # Export of the PV, EV and AC of each date as CSV.
  # Mixed into CalculateEvmLogic::CalculateEvm, whose instance variables the methods use.
  module CsvExport
    # Create data for csv export.
    #
    # @return [String] csv text: a row of the dates, then rows of PV, EV and AC
    def to_csv
      Redmine::Export::CSV.generate do |csv|
        # date range
        evm_date_range = csv_date_range
        # title
        csv << ["DATE", *evm_date_range]
        # evm values each date
        csv << ["PV", *csv_cumulative_values(@pv, evm_date_range)]
        csv << ["EV", *csv_cumulative_values(@ev, evm_date_range)]
        csv << ["AC", *csv_cumulative_values(@ac, evm_date_range)]
      end
    end

    private

    # Dates of csv export, from the first to the last date of PV, EV and AC.
    # EV and AC have no value after the basis date, so their last dates are
    # capped at it. The plan is exported up to its due date.
    #
    # @return [Array<Date>] dates
    def csv_date_range
      csv_max_date = [[@ev.max_date, @basis_date].min, [@ac.max_date, @basis_date].min, @pv.due_date].max
      (csv_start_date..csv_max_date).to_a
    end

    # The first date of csv export: not after the basis date, whose values are
    # always in it (EV and AC may have dates after the basis date only).
    #
    # @return [Date] date
    def csv_start_date
      [@ev.min_date, @ac.min_date, @pv.start_date, @basis_date].min
    end

    # Cumulative values of each date for csv export.
    #
    # @param [BaseCalculateEvm] calc_evm PV, EV or AC
    # @param [Array] dates dates of csv
    # @return [Array] cumulative value of each date, rounded. nil is no value on the date.
    def csv_cumulative_values(calc_evm, dates)
      dates.map { |csv_date| calc_evm.cumulative[csv_date]&.round(2) }
    end
  end
end
