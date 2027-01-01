require File.expand_path("../../test_helper", __dir__)

# Unit test for BaselineDataFetcher (lib/baseline_data_fetcher.rb).
#
# Called as BaselineDataFetcher.project_baseline(...) /
# .selectable_baseline_list(...) (see ProjectEvmBuilder#build_project_evm).
#
# #selectable_baseline_list is covered by the functional tests of the pages that list them.
class BaselineDataFetcherTest < ActiveSupport::TestCase
  def test_project_baseline_returns_nil_without_querying_when_baseline_id_is_blank
    assert_nil BaselineDataFetcher.project_baseline(nil, nil)
    assert_nil BaselineDataFetcher.project_baseline("", nil)
  end

  def test_project_baseline_returns_the_issues_of_a_baseline_of_the_project
    project = Project.generate!
    baseline = create_baseline(project)

    assert_equal baseline.evmbaselineIssues.to_a,
                 BaselineDataFetcher.project_baseline(baseline.id.to_s, project).to_a
  end

  def test_project_baseline_does_not_find_a_baseline_of_another_project
    baseline = create_baseline(Project.generate!)

    assert_raises(ActiveRecord::RecordNotFound) do
      BaselineDataFetcher.project_baseline(baseline.id, Project.generate!)
    end
  end

  def test_project_baseline_does_not_find_a_deleted_baseline
    project = Project.generate!
    baseline = create_baseline(project)
    baseline.destroy

    assert_raises(ActiveRecord::RecordNotFound) do
      BaselineDataFetcher.project_baseline(baseline.id, project)
    end
  end

  def test_module_function_keeps_these_methods_private_if_ever_mixed_in
    host_class = Class.new { include BaselineDataFetcher }

    assert_raises(NoMethodError) { host_class.new.project_baseline(nil, nil) }
  end

  private

  def create_baseline(project)
    baseline = Evmbaseline.new(project_id: project.id, subject: "baseline", description: "description",
                               author_id: 2, based_on: Date.new(2026, 1, 5))
    baseline.evmbaselineIssues.build(issue_id: 1, start_date: Date.new(2026, 1, 5),
                                     due_date: Date.new(2026, 1, 9), estimated_hours: 8)
    baseline.save!
    baseline
  end
end
