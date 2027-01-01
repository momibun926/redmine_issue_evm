# Builds the project-level CalculateEvm object.
#
# Used by both the main EVM page (EvmsController#create_evm_data) and the
# project overview (EvmHookViewListener#view_projects_show_left), so that
# they calculate the same way: look up the baseline, fetch the project's
# issues/costs, and build a CalculateEvm from them.
#
# Include it alongside IssueDataFetcher: #build_project_evm calls
# #evm_issues / #evm_costs / #planned_issues / #costs_of on self.
module ProjectEvmBuilder
  # @param [Project] project project (descendants are included, same as
  #   evm_issues/evm_costs).
  # @param [Hash] cfg_param EVM calculation options (see CalculateEvmLogic::CalculateEvm#initialize).
  #   Only :baseline_id is read directly here; the rest is forwarded as-is.
  # @param [Enumerable<Issue>] issues target issues of EVM: give them when the
  #   caller has read them already (the main page uses them for the hidden risks too)
  # @param [Enumerable<EvmbaselineIssue>, nil] baselines issues of the selected baseline, likewise
  # @param [Enumerable<Issue>, nil] planned issues of the baseline that EV and AC are of
  #   (IssueDataFetcher#planned_issues), likewise; not used without a baseline
  # @return [CalculateEvmLogic::CalculateEvm] project-level EVM
  def build_project_evm(project, cfg_param, issues: evm_issues(project),
                        baselines: BaselineDataFetcher.project_baseline(cfg_param[:baseline_id], project),
                        planned: nil)
    # With a baseline, only its issues are counted: the plan, the EV and the AC are of the same work.
    # A baseline without issues is not used (the issues now are the plan).
    baselines = baselines.presence
    if baselines
      ids = baselines.map(&:issue_id)
      cfg_param = cfg_param.merge(ev_issues: planned || planned_issues(project, ids))
      actual_cost = costs_of(planned_issues(project, ids))
    else
      actual_cost = evm_costs(project)
    end
    # Fully qualified, not bare CalculateEvm.new: Ruby resolves a bare
    # *constant* lexically (by where the code is textually written), unlike
    # a bare *method* call (resolved via the receiver's ancestor chain at
    # call time, which is why evm_issues/evm_costs above work unqualified).
    # This module is defined at the top level, not lexically inside
    # CalculateEvmLogic, so an unqualified CalculateEvm would raise
    # NameError here regardless of what includes ProjectEvmBuilder.
    CalculateEvmLogic::CalculateEvm.new(baselines, issues, actual_cost, cfg_param)
  end
end
