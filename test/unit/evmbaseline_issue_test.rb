require File.expand_path("../test_helper", __dir__)

# EvmbaselineIssue: a copy of the plan of one issue, kept in a baseline.
class EvmbaselineIssueTest < ActiveSupport::TestCase
  fixtures :projects, :users

  def test_it_belongs_to_the_baseline
    baseline = Evmbaseline.create!(project_id: 1, author_id: 2, subject: "plan",
                                   description: "d", based_on: Date.new(2026, 1, 1))
    record = EvmbaselineIssue.create!(evmbaseline_id: baseline.id, issue_id: 1, start_date: Date.new(2026, 1, 5),
                                      due_date: Date.new(2026, 1, 9), estimated_hours: 8.0)

    assert_equal baseline, record.evmbaseline
    assert_equal [record], baseline.evmbaselineIssues.to_a
  end

  def test_the_issues_are_deleted_with_the_baseline
    baseline = Evmbaseline.create!(project_id: 1, author_id: 2, subject: "plan",
                                   description: "d", based_on: Date.new(2026, 1, 1))
    EvmbaselineIssue.create!(evmbaseline_id: baseline.id, issue_id: 1)

    assert_difference "EvmbaselineIssue.count", -1 do
      baseline.destroy
    end
  end
end
