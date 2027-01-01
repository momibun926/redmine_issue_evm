require File.expand_path("evm_functional_test_helper", __dir__)

# The period that the page of a new baseline proposes: that of the plan of the EVM.
class EvmbaselinesControllerNewPeriodTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  tests EvmbaselinesController

  def setup
    sign_in_as_project_member
  end

  # the later of the due dates and the version due dates
  def test_new_proposes_the_date_of_a_version_when_it_is_later_than_the_due_dates
    version = Version.create!(project: @project, name: "Release 9", effective_date: Date.new(2026, 3, 1))
    issue = Issue.where(project_id: @project.id).order(:id).first
    issue.update_columns(due_date: nil, fixed_version_id: version.id) # rubocop:disable Rails/SkipsModelValidations

    get :new, params: { project_id: @project.id }

    assert_equal Date.new(2026, 3, 1), controller_ivar(:due_date)
  end

  # as the BAC of the EVM: an issue that starts after its due date is not in the plan
  def test_new_proposes_the_bac_of_the_issues_of_the_plan
    version = Version.create!(project: @project, name: "Past release", effective_date: Date.new(2025, 1, 1))
    issue = Issue.where(project_id: @project.id).order(:id).first
    issue.update_columns(due_date: nil, fixed_version_id: version.id) # rubocop:disable Rails/SkipsModelValidations

    get :new, params: { project_id: @project.id }

    assert_equal 60.0 - issue.estimated_hours, controller_ivar(:bac)
  end
end
