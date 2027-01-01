module EvmBenchmark
  # Measures the steps of the calculation of the main page one by one, with the
  # project made by Seeder: where the time of a page goes.
  #
  # The steps are those of EvmsController#index (see Runner), in the same
  # order, but each of them is measured on its own: reading the issues, the
  # costs and the baseline, the EV, AC and PV calculations, the data of the
  # charts and the counts beside the values.
  class StageRunner
    # l(:label), which the methods of IssueDataFetcher use as they do in a controller
    include Redmine::I18n
    include IssueDataFetcher
    include EvmSettingParamBuilder
    include EvmBaselineVariance

    # The step of the whole calculation
    WHOLE = "CalculateEvm (all of the above)".freeze
    # Columns of the table: title and width
    COLUMNS = [["step", 20], ["queries", 8], ["wall(ms)", 10], ["cpu(ms)", 10]].freeze

    # @param [Integer] repeat number of the measurements (the fastest is shown)
    # @param [Boolean] holidays exclude the holidays?
    # @param [Boolean] baseline use the baseline?
    # @param [IO] out where the table is written
    def initialize(repeat: Runner::REPEAT, holidays: true, baseline: true, out: $stdout)
      @repeat = repeat
      @out = out
      @project = EvmBenchmark.project || raise("No data. Run redmine_issue_evm:benchmark:seed first.")
      setting = Evmsetting.find_by!(project_id: @project.id)
      User.current = User.active.find_by!(admin: true)
      @baseline_record = baseline ? BaselineDataFetcher.selectable_baseline_list(@project).first : nil
      @cfg = cfg_param_from_setting(setting).merge(basis_date: User.current.time_to_date(Time.current),
                                                   exclude_holiday: holidays,
                                                   baseline_id: @baseline_record&.id)
    end

    # Measure every step and print the table. The run whose steps took the
    # least time in all is shown: the first one is slower because the code,
    # the database and the holidays are cold.
    #
    # @return [Array<Hash>] the steps of that run
    def run
      @out.puts header
      runs = Array.new(@repeat) { measure_stages }
      stages = runs.min_by { |run| run.sum { |stage| stage[:wall] } }
      @out.puts format_table(stages)
      stages
    end

    private

    # The first line of the output: the project and how it is measured.
    def header
      "Project #{@project.identifier}: #{project_issues(@project).count} issues. " \
        "Holidays #{@cfg[:exclude_holiday] ? 'on' : 'off'}, " \
        "baseline #{@baseline_record ? 'yes' : 'no'}. Best of #{@repeat} (by the total)."
    end

    # One measurement of every step, in the order of the page.
    #
    # @return [Array<Hash>] name, queries, wall and cpu of each step
    def measure_stages
      @stages = []
      calculate_values
      calculate_page_information
      @stages
    end

    # Reading the records, then the EV, AC and PV calculations, then the whole
    # CalculateEvm object the page uses (it calculates the same again: its time
    # is the sum of the steps above it, not a step of its own).
    def calculate_values
      @issues = issues = stage("read the issues") { evm_issues(@project).to_a }
      @baselines = baselines = stage("read the baseline") do
        BaselineDataFetcher.project_baseline(@cfg[:baseline_id], @project)&.to_a
      end
      # With a baseline, the EV, the AC and the hidden risks are of its issues (ProjectEvmBuilder)
      @planned = planned = read_planned_issues(baselines)
      costs = read_costs(baselines)
      stage("EV") do
        CalculateEv.new(@cfg[:basis_date], planned || issues, baselines&.to_h { |r| [r.issue_id, r.estimated_hours] })
      end
      stage("AC") { CalculateAc.new(@cfg[:basis_date], costs) }
      stage("PV (issues)") { calculate_pv(issues) }
      stage("PV (baseline)") { calculate_pv(baselines) } if baselines.present?
      @evm = stage(WHOLE) do
        CalculateEvmLogic::CalculateEvm.new(baselines, issues, costs, @cfg.merge(ev_issues: planned))
      end
    end

    # The spent time of the issues of the page: those of the baseline, if any.
    def read_costs(baselines)
      return stage("read the costs") { evm_costs(@project) } if baselines.blank?

      stage("read their costs") { costs_of(planned_issues(@project, baselines.map(&:issue_id))) }
    end

    # The issues of the baseline, nil without one.
    def read_planned_issues(baselines)
      return if baselines.blank?

      stage("read planned issues") { planned_issues(@project, baselines.map(&:issue_id)).to_a }
    end

    # PV of the issues, as CalculateEvm makes it.
    def calculate_pv(issues)
      CalculatePv.new(@cfg[:basis_date], issues, @cfg[:region], @cfg[:exclude_holiday])
    end

    # The data of the charts and the counts the main page shows beside the values.
    def calculate_page_information
      stage("EVM chart data") { ChartDataMaker.evm_chart_data(@evm) }
      stage("performance chart") { ChartDataMaker.performance_chart_data(@evm) }
      stage("project metrics") { project_metrics(@project, @evm) }
      stage("count of versions") { selectable_version_list(@project, @baseline_record&.id).to_a.size }
      stage("count of assignees") { assignee_ids(@project, @baseline_record&.id).size }
      stage("count of trackers") { selectable_tracker_list(@project, @baseline_record&.id).to_a.size }
      stage("list of parents") { selectable_parent_issues_list(@project).to_a.size }
      stage("baseline variance") do
        baseline_variance_amounts(@evm, @cfg[:working_hours], @cfg[:exclude_holiday], @cfg[:region])
      end
      # With the issues and the baseline read above, as the main page shares them
      # (EvmsController#create_evm_data).
      stage("hidden risks (SV, CV)") { EvmHiddenRisks.new(@planned || @issues, @baselines, @cfg[:basis_date]) }
    end

    # Measure a step and keep its numbers.
    #
    # @return [Object] what the block returns
    def stage(name)
      value = nil
      numbers = EvmBenchmark.measure { value = yield }
      @stages << numbers.merge(name: name)
      value
    end

    # The table of the steps and their total, the numbers aligned to the right.
    def format_table(stages)
      rows = stages.map { |stage| [stage[:name], stage[:queries], stage[:wall], stage[:cpu]] }
      [COLUMNS.map(&:first), *rows, total_row(stages)].map { |row| table_line(row) }.join("\n")
    end

    # The total of the steps. The whole CalculateEvm object calculates what the steps above it
    # do: it is not in the total.
    def total_row(stages)
      steps = stages.reject { |s| s[:name] == WHOLE }
      ["total", *%i[queries wall cpu].map { |key| steps.sum { |s| s[key] } }]
    end

    # A line of the table: the name aligned to the left, the numbers to the right.
    def table_line(row)
      cells = row.each_with_index.map do |cell, i|
        width = COLUMNS[i].last
        i.zero? ? cell.to_s.ljust(width) : cell.to_s.rjust(width)
      end
      cells.join(" ")
    end
  end
end
