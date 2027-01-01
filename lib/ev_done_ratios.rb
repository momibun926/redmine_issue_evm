# The done ratio of an issue on each date, for CalculateEv: the one the issue was
# created with and the changes of the journals. It uses the instance variable
# @basis_date of CalculateEv, its #hours_of and the journals of EvIssueReader.
module EvDoneRatios
  private

  # The done ratio the issue was created with, on the date it was created: the
  # value before the first change, or the current one when it never changed.
  # Nothing for an issue without hours, one created after the basis date, or a
  # parent whose done ratio comes from its children.
  #
  # @param [Issue] issue issue
  # @return [Hash{Date => Integer}] the date and the ratio, or empty
  def initial_done_ratio(issue)
    first_change = journals_of(issue).first
    ratio = first_change ? first_change.old_ratio.to_i : issue.done_ratio
    # most issues are created with 0: the rest is read only for the others
    return {} unless ratio.positive? && hours_of(issue).positive? && !issue.done_ratio_derived?

    created_on = issue.created_on
    return {} if created_on.nil? || created_on > end_of_basis_date

    { User.current.time_to_date(created_on) => ratio }
  end

  # Done ratio of the dates of the changes until the basis date, and of the close.
  #
  # @param [Issue] issue issue
  # @param [Date, nil] closed_dt closed date of the issue (its ratio is 100)
  # @return [Hash{Date => Integer}] done ratio of each date
  def changed_done_ratio(issue, closed_dt)
    changes = journals_of(issue).reject { |jnl| jnl.created_on > end_of_basis_date }
    ratio_hash = changes.to_h { |jnl| [User.current.time_to_date(jnl.created_on), jnl.ratio.to_i] }
    # when closed date exist, ratio=100
    ratio_hash[closed_dt] = 100 unless closed_dt.nil?
    ratio_hash
  end

  # The last moment of the basis date. Made once: it is compared with every
  # issue and every change, and making it each time takes longer than the rest.
  #
  # @return [Time, ActiveSupport::TimeWithZone] time (see EvmDayEnd)
  def end_of_basis_date
    @end_of_basis_date ||= EvmDayEnd.of(@basis_date)
  end
end
