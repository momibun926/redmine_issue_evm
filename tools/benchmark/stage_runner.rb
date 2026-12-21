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
      costs = stage("read the costs") { evm_costs(@project) }
      @baselines = baselines = stage("read the baseline") do
        BaselineDataFetcher.project_baseline(@cfg[:baseline_id])&.to_a
      end
      stage("EV") { CalculateEv.new(@cfg[:basis_date], issues) }
      stage("AC") { CalculateAc.new(@cfg[:basis_date], costs) }
      # PV writes the due date of the version into an issue that has none, so
      # it is measured with issues of its own: with the issues read above, a
      # second measurement would have less to look up than the page does.
      stage("PV (issues)") { calculate_pv(evm_issues(@project).to_a) }
      stage("PV (baseline)") { calculate_pv(baselines) } if baselines.present?
      @evm = stage("CalculateEvm (all of the above)") do
        CalculateEvmLogic::CalculateEvm.new(baselines, evm_issues(@project).to_a, costs, @cfg)
      end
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
      stage("count of versions") { count_version_list(@project) }
      stage("count of assignees") { count_assignee_list(@project) }
      stage("count of trackers") { count_tracker_list(@project) }
      stage("list of parents") { selectable_parent_issues_list(@project).to_a.size }
      stage("count excluded") { exclude_issue_count(@project) }
      stage("baseline variance") do
        baseline_variance_amounts(@evm, @cfg[:working_hours], @cfg[:exclude_holiday], @cfg[:region])
      end
      # With the issues and the baseline read above, as the main page shares them
      # (EvmsController#create_evm_data).
      stage("hidden risks (SV, CV)") { EvmHiddenRisks.new(@issues, @baselines, @cfg[:basis_date]) }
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
      total = ["total", stages.sum { |s| s[:queries] }, stages.sum { |s| s[:wall] }, stages.sum { |s| s[:cpu] }]
      [COLUMNS.map(&:first), *rows, total].map { |row| table_line(row) }.join("\n")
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
