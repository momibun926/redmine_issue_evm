# Baseline data fetcher
# This module is a function to collect baseline records necessary to calculate EVM
# It also collects a selectable list that is optionally specified
#
# Called as BaselineDataFetcher.project_baseline(...) /
# .selectable_baseline_list(...): the methods take an explicit id/project
# and read no controller state.
module BaselineDataFetcher
  module_function

  # Get Issues of Baseline.(start date, due date, estimated hours)
  # The caller decides the baseline (the selected one, or Evmbaseline.latest_of).
  #
  # @param [Numeric, nil] baseline_id baseline id
  # @return [ActiveRecord::Relation<EvmbaselineIssue>, nil] issues of the baseline, nil when baseline_id is blank
  def project_baseline(baseline_id)
    Evmbaseline.where(id: baseline_id).first.evmbaselineIssues if baseline_id.present?
  end

  # get selectable list of baseline
  #
  # @param [Project] proj project object
  # @return [ActiveRecord::Relation<Evmbaseline>] baselines, the newest first
  def selectable_baseline_list(proj)
    Evmbaseline.newest_first(proj)
  end
end
