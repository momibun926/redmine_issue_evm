module EvmBenchmark
  # Measures the calculations of the EVM pages with the project made by Seeder:
  # the number of the SQL queries, the time and the CPU time.
  #
  # What it measures is what the controllers calculate (EvmsController,
  # EvmBreakdownController and EvmHookViewListener, the same methods in the
  # same order). The views are not rendered.
  class Runner
    # l(:label), which the methods of IssueDataFetcher use as they do in a controller
    include Redmine::I18n
    include IssueDataFetcher
    include ProjectEvmBuilder
    include EvmSettingParamBuilder
    include EvmBaselineVariance

    # Number of the measurements of each case. The fastest is shown: the
    # first one is slower because the code and the database are cold.
    REPEAT = 3
    # Parents selected in the case of a few parents
    FEW_PARENTS = 5
    # Columns of the table: title and width
    COLUMNS = [["page", 14], ["holidays", 9], ["baseline", 9], ["queries", 8], ["wall(ms)", 10], ["cpu(ms)", 10]].freeze

    # @param [Integer] repeat number of the measurements of each case
    # @param [IO] out where the table is written
    def initialize(repeat: REPEAT, out: $stdout)
      @repeat = repeat
      @out = out
      @project = EvmBenchmark.project || raise("No data. Run redmine_issue_evm:benchmark:seed first.")
      @setting = Evmsetting.find_by!(project_id: @project.id)
      @baseline = BaselineDataFetcher.selectable_baseline_list(@project).first
      User.current = User.active.find_by!(admin: true)
    end

    # Measure every case and print the table.
    def run
      @out.puts header
      results = cases.map { |name, use_holiday, use_baseline| measure_case(name, use_holiday, use_baseline) }
      @out.puts format_table(results)
      results
    end

    private

    # [name, exclude holidays, use the baseline] of each case
    def cases
      names = %i[overview main risk_pages versions assignees trackers parents_few parents_all]
      names.product([true, false], [false, true]).map { |name, holiday, baseline| [name, holiday, baseline] }
    end

    # The first line of the output: what the project has, and how it is measured.
    def header
      issues = project_issues(@project)
      "Project #{@project.identifier}: #{issues.count} issues " \
        "(#{issues.where.not(parent_id: nil).count} children, " \
        "#{target_issue_count(@project)} are targets of the EVM), " \
        "#{issues.distinct.count(:assigned_to_id)} assignees (#{issues.where(assigned_to_id: nil).count} issues " \
        "without), #{issues.distinct.count(:tracker_id)} trackers, " \
        "#{TimeEntry.where(project_id: @project.id).count} time entries, " \
        "#{Journal.where(journalized_type: 'Issue', journalized_id: issues.select(:id)).count} journals, " \
        "#{EvmbaselineIssue.where(evmbaseline_id: @baseline&.id).count} baseline issues. " \
        "Best of #{@repeat}. DB: #{ActiveRecord::Base.connection.adapter_name}"
    end

    # The measurements of a case, the fastest.
    def measure_case(name, use_holiday, use_baseline)
      cfg = cfg_param(use_holiday, use_baseline)
      runs = Array.new(@repeat) { EvmBenchmark.measure { send(:"calculate_#{name}", cfg) } }
      runs.min_by { |run| run[:wall] }.merge(name: name, holiday: use_holiday, baseline: use_baseline)
    end

    # The options of the calculation of a case: those of the setting, today, and the holidays
    # and the baseline of the case.
    def cfg_param(use_holiday, use_baseline)
      cfg_param_from_setting(@setting).merge(basis_date: User.current.time_to_date(Time.current),
                                             exclude_holiday: use_holiday,
                                             baseline_id: use_baseline ? @baseline.id : nil)
    end

    # The project overview page (EvmHookViewListener).
    def calculate_overview(cfg)
      build_project_evm(@project, cfg)
    end

    # The main page (EvmsController#index): the values, the charts and the other information.
    # As the page does, the issues and the baseline are read once and shared by
    # the calculation and the hidden risks (EvmsController#create_evm_data).
    def calculate_main(cfg)
      issues = evm_issues(@project).to_a
      baselines = BaselineDataFetcher.project_baseline(cfg[:baseline_id])&.to_a
      evm = build_project_evm(@project, cfg, issues: issues, baselines: baselines)
      ChartDataMaker.evm_chart_data(evm)
      ChartDataMaker.performance_chart_data(evm)
      project_metrics(@project, evm)
      main_page_counts
      baseline_variance_amounts(evm, cfg[:working_hours], cfg[:exclude_holiday], cfg[:region])
      EvmHiddenRisks.new(issues, baselines, cfg[:basis_date])
    end

    # The delays and overruns that the totals of SV and CV can hide, read from
    # the records (the pages of their issues read them on their own).
    def hidden_risks(cfg)
      EvmHiddenRisks.new(evm_issues(@project), BaselineDataFetcher.project_baseline(cfg[:baseline_id]),
                         cfg[:basis_date])
    end

    # The pages of the issues not started or not finished, and over their estimate
    # (EvmRiskIssuesController): the same groups, and what their lists show of them (the EV,
    # the spent time and, with a baseline, its plan).
    def calculate_risk_pages(cfg)
      risks = hidden_risks(cfg)
      issues = EvmHiddenRisks::GROUPS.flat_map { |group| risks.public_send(group).issues }
      EvmbaselineIssue.where(evmbaseline_id: cfg[:baseline_id], issue_id: issues.map(&:id)).to_a if cfg[:baseline_id]
      EvmIssueListValues.new(issues, cfg[:basis_date])
    end

    # The counts the main page shows beside the values.
    def main_page_counts
      count_version_list(@project)
      count_assignee_list(@project)
      count_tracker_list(@project)
      selectable_parent_issues_list(@project).to_a.size
      exclude_issue_count(@project)
    end

    # The page of the versions, all of them selected.
    def calculate_versions(cfg)
      selectable_version_list(@project).each do |row|
        condition = { fixed_version_id: row.fixed_version_id }
        calculate_breakdown(cfg, evm_issues(@project, condition), evm_costs(@project, condition))
      end
    end

    # The page of the assignees (EvmassigneesController), all of them selected, the issues
    # without an assignee too.
    def calculate_assignees(cfg)
      selectable_assignee_list(@project).each_value do |id|
        condition = { assigned_to_id: id.presence }
        assignee_name(id)
        calculate_breakdown(cfg, evm_issues(@project, condition), evm_costs(@project, condition))
      end
    end

    # The page of the trackers (EvmtrackersController), all of them selected.
    def calculate_trackers(cfg)
      selectable_tracker_list(@project).each do |row|
        condition = { tracker_id: row.tracker_id }
        Tracker.where(id: row.tracker_id).pluck(:name)
        calculate_breakdown(cfg, evm_issues(@project, condition), evm_costs(@project, condition))
      end
    end

    # The page of the parent issues, a few of them selected.
    def calculate_parents_few(cfg)
      calculate_parents(cfg, FEW_PARENTS)
    end

    # The page of the parent issues, all of them selected.
    def calculate_parents_all(cfg)
      calculate_parents(cfg, nil)
    end

    # The page of the parent issues with the first parents selected (all of them when limit is nil).
    def calculate_parents(cfg, limit)
      ids = selectable_parent_issues_list(@project).limit(limit).pluck(:id)
      ids.each { |id| calculate_breakdown(cfg, parent_issues(id), parent_issue_costs(id)) }
    end

    # The EVM of an item of a breakdown page (EvmBreakdownController#create_evm_data).
    def calculate_breakdown(cfg, issues, costs)
      CalculateEvmLogic::CalculateEvm.new(nil, issues, costs, cfg)
    end

    # The table of the results, the numbers aligned to the right.
    def format_table(results)
      rows = results.map do |result|
        [result[:name], result[:holiday] ? "on" : "off", result[:baseline] ? "yes" : "no",
         result[:queries], result[:wall], result[:cpu]]
      end
      [COLUMNS.map(&:first), *rows].map { |row| table_line(row) }.join("\n")
    end

    # A line of the table: the texts aligned to the left, the numbers to the right.
    def table_line(row)
      cells = row.each_with_index.map do |cell, i|
        width = COLUMNS[i].last
        i < 3 ? cell.to_s.ljust(width) : cell.to_s.rjust(width)
      end
      cells.join(" ")
    end
  end
end
