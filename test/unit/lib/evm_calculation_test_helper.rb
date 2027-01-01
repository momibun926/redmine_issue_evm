# Shared test support for unit-testing the EVM calculation core
# (BaseCalculateEvm / CalculateAc / CalculatePv / CalculateEv / CalculateEvm).
#
# CalculateEv reads the journals of the done ratio and the statuses from the database
# (EvIssueReader, see lib/calculate_ev.rb and lib/ev_issue_reader.rb). That collaboration
# is exactly what a *unit* test for the calculation logic should not depend on: pulling in
# real Journal/Issue fixtures would turn every EV test into a full integration test.
#
# So this file overrides those methods directly on CalculateEv to read from plain Ruby
# doubles (FakeIssue/FakeJournal below) instead of the database. This is a test seam
# only: it is loaded from test files, never from the plugin itself, so runtime behavior
# in the actual application (a real Redmine request) is unchanged. (The reading of the
# database itself is tested with real records: issue_data_fetcher_summary_test.rb and
# calculate_evm_queries_test.rb.)
require File.expand_path("../../test_helper", __dir__)

# Minimal stand-in for a change of the done ratio (EvIssueReader::DoneRatio),
# exposing only what EvDoneRatios actually reads: created_on, the new done ratio
# of that journal entry and the one before it.
FakeJournal = Struct.new(:created_on, :ratio, :old_ratio)

# Minimal stand-in for a Redmine Issue, exposing only what
# CalculatePv#calculate_planned_value and CalculateEv#calculate_earned_value
# actually read.
#
# - journal_entries: array of FakeJournal, returned by the CalculateEv#journals_of test
#   seam below.
# - id: the same for an issue and its row in a baseline (nil in the tests of one issue).
FakeIssue = Struct.new(:start_date, :due_date, :estimated_hours, :done_ratio,
                       :closed_on, :has_children, :journal_entries, :id, :created_on) do
  # the row of an issue in a baseline (EvmbaselineIssue) names its issue so
  alias_method :issue_id, :id

  def closed?
    !closed_on.nil?
  end

  def children?
    !!has_children
  end

  def done_ratio_derived?
    !!has_children
  end
end

# The seam is a module that is prepended: its methods come before those of CalculateEv, and
# `super` reaches the real ones. (Defining them in `class CalculateEv` itself would replace
# the real ones, and `super` would find nothing.)
module EvCalculationTestSeam
  # Test seam: FakeIssue objects have no journals in the database to read in one query.
  # Real issues still go through EvIssueReader, so loading this file does not change
  # other tests that run in the same process (e.g. under `rake redmine:plugins:test`).
  # See file comment above.
  def ev_journals_by_issue(issues)
    return {} if issues.any?(FakeIssue)

    super
  end

  private

  # Test seam: the journals of a FakeIssue.
  def journals_of(issue)
    return super unless issue.is_a?(FakeIssue)

    issue.journal_entries || []
  end
end

CalculateEv.prepend(EvCalculationTestSeam) unless CalculateEv.include?(EvCalculationTestSeam)

# Temporarily replaces a method of an object (class method, or a method of one
# instance) for the duration of a block.
#
# Minitest 6 no longer ships "minitest/mock" (it moved to the separate
# minitest-mock gem), so this keeps the tests independent of the Minitest
# version. It behaves like Minitest::Mock's #stub: a value is returned as it
# is, a callable (lambda) is called with the arguments of the stubbed call.
module EvmTestStubs
  # @param [Object] target class, module or instance whose method is replaced
  # @param [Symbol] name method name
  # @param [Object] value_or_callable return value, or a callable that receives the call's arguments
  # @return the value of the block
  def stub_method(target, name, value_or_callable)
    singleton = target.singleton_class
    original = singleton.instance_method(name) if own_singleton_method?(singleton, name)
    singleton.send(:define_method, name) do |*args, **kwargs, &blk|
      next value_or_callable unless value_or_callable.respond_to?(:call)

      kwargs.empty? ? value_or_callable.call(*args, &blk) : value_or_callable.call(*args, **kwargs, &blk)
    end
    yield
  ensure
    original ? singleton.send(:define_method, name, original) : singleton.send(:remove_method, name)
  end

  private

  def own_singleton_method?(singleton, name)
    singleton.method_defined?(name, false) || singleton.private_method_defined?(name, false)
  end
end

# Builds a CalculateEvm from fake issues, for the tests that include it.
module EvmCalculationBuilder
  # Options of CalculateEvm: ETC by CPI, with the forecast, the holidays not left out.
  #
  # @param [Date] basis_date basis date
  # @param [Hash] overrides other options, or other values of them
  # @return [Hash] options
  def evm_options(basis_date, **overrides)
    { basis_date: basis_date, forecast: true, etc_method: "method2",
      exclude_holiday: false, region: nil }.merge(overrides)
  end

  # @param [Array<FakeIssue>] issues issues
  # @param [Date] basis_date basis date
  # @param [Hash{Date => Numeric}] costs spent time of each date
  # @param [Array<FakeIssue>, nil] baselines issues of the baseline
  # @param [Hash] overrides see #evm_options
  # @return [CalculateEvmLogic::CalculateEvm]
  def build_evm(issues, basis_date, costs = {}, baselines: nil, **overrides)
    CalculateEvmLogic::CalculateEvm.new(baselines, issues, costs, evm_options(basis_date, **overrides))
  end

  # An issue planned on Jan 5-9 2026 (five days). A done ratio is set on Jan 5.
  def january_issue(hours, ratio: 0, closed_on: nil)
    journals = ratio.positive? ? [FakeJournal.new(Time.utc(2026, 1, 5, 3), ratio)] : []
    FakeIssue.new(Date.new(2026, 1, 5), Date.new(2026, 1, 9), hours, ratio, closed_on, false, journals)
  end
end

ActiveSupport.on_load(:active_support_test_case) { include EvmTestStubs }
