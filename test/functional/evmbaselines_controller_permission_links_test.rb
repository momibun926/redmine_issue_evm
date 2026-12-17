require File.expand_path("evm_functional_test_helper", __dir__)

# The list of the baselines shows the links to create, edit and delete a
# baseline only to those who can edit baselines; those who can only view them
# see the list and the link to show each one.
class EvmbaselinesControllerPermissionLinksTest < Redmine::ControllerTest
  tests EvmbaselinesController
  include EvmFunctionalTestSupport

  def setup
    sign_in_as_project_member
    @baseline = create_baseline("latest baseline", Time.utc(2026, 1, 3),
                                [[@issue1, Date.new(2026, 1, 5), Date.new(2026, 1, 9), 40.0]])
  end

  def test_who_can_edit_baselines_gets_every_link
    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_select "div.contextual a.icon-add"
    assert_select "td.buttons a.icon-zoom-in", 1
    assert_select "td.buttons a.icon-edit", 1
    assert_select "td.buttons a.icon-del", 1
  end

  def test_who_can_only_view_baselines_gets_the_list_and_the_show_links
    Role.find(1).remove_permission!(:manage_evmbaselines)

    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_select "tr.baseline td.subject", text: "latest baseline"
    assert_select "td.buttons a.icon-zoom-in", 1
    assert_select "div.contextual a.icon-add", 0
    assert_select "td.buttons a.icon-edit", 0
    assert_select "td.buttons a.icon-del", 0
  end

  def test_the_actions_stay_denied_without_the_permission
    Role.find(1).remove_permission!(:manage_evmbaselines)

    get :edit, params: { project_id: @project.id, id: @baseline.id }

    assert_response :forbidden
  end
end
