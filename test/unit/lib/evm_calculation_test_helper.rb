# Shared test support for unit-testing the EVM calculation core
# (BaseCalculateEvm / CalculateAc / CalculatePv / CalculateEv / CalculateEvm).
#
# CalculateEv reads the journals of the done ratio and a child Issue from the database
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

# Minimal stand-in for a Redmine Journal, exposing only what
# CalculateEv#daily_done_ratio actually reads: created_on and
# details.first.value (the new done_ratio value of that journal entry).
FakeJournal = Struct.new(:created_on, :ratio) do
  def details
    [Struct.new(:value).new(ratio.to_s)]
  end
end

# Minimal stand-in for a Redmine Issue, exposing only what
# CalculatePv#calculate_planned_value and CalculateEv#calculate_earned_value
# actually read.
#
# - journal_entries: array of FakeJournal, returned by the CalculateEv#journals_of test
#   seam below.
# - child_issue: a single FakeIssue, returned by the CalculateEv#issue_child test seam
#   below (mirrors EvIssueReader#issue_child, which returns one child issue).
FakeIssue = Struct.new(:start_date, :due_date, :estimated_hours, :done_ratio,
                       :closed_on, :has_children, :journal_entries, :child_issue) do
  def closed?
    !closed_on.nil?
  end

  def children?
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
  def ev_journals_by_issue(issues, basis_date)
    return {} if issues.any?(FakeIssue)

    super
  end

  # Test seam: the child of a FakeIssue.
  def issue_child(issue)
    return super unless issue.is_a?(FakeIssue)

    issue.child_issue
  end

  private

  # Test seam: the journals of a FakeIssue.
  def journals_of(issue, basis_date)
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

ActiveSupport.on_load(:active_support_test_case) { include EvmTestStubs }
