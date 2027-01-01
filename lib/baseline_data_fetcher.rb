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
  # @param [Integer, String, nil] baseline_id baseline id
  # @param [Project] project project of the baseline
  # @return [ActiveRecord::Relation<EvmbaselineIssue>, nil] issues of the baseline, nil when baseline_id is blank
  # @raise [ActiveRecord::RecordNotFound] when the project has no such baseline (a 404 page):
  #   to calculate without it would change the values without saying so
  def project_baseline(baseline_id, project)
    Evmbaseline.find_by!(id: baseline_id, project_id: project.id).evmbaselineIssues if baseline_id.present?
  end

  # get selectable list of baseline
  #
  # @param [Project] proj project object
  # @return [ActiveRecord::Relation<Evmbaseline>] baselines, the newest first
  def selectable_baseline_list(proj)
    Evmbaseline.newest_first(proj)
  end
end
