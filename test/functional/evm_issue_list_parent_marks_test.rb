require File.expand_path("evm_functional_test_helper", __dir__)

# The marks of the parent issues in the issue lists.
class EvmIssueListParentMarksTest < Redmine::ControllerTest
  include EvmFunctionalTestSupport

  tests EvmparenthoursController

  def setup
    sign_in_as_project_member
    create_evm_setting
  end

  def test_a_parent_with_estimated_time_has_the_warning_mark
    parent = create_parent_with_child("Parent", 10)

    get :index, params: { project_id: @project.id, basis_date: "2026-01-20" }

    assert_select "tr#issue-#{parent.id} td.evm-parent-mark span.evm-badge-parent-hours",
                  text: I18n.t(:label_parent_mark_with_hours)
  end

  def test_the_mark_of_a_parent_without_estimated_time_and_none_for_a_leaf
    parent = create_parent_with_child("Parent", 0)
    helper = EvmparenthoursController.helpers

    assert_includes helper.evm_parent_mark(parent), "evm-badge-parent\""
    assert_nil helper.evm_parent_mark(parent.children.first)
  end
end
