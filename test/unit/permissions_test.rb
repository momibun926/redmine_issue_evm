require File.expand_path("../test_helper", __dir__)

# The permissions declared in init.rb.
class PermissionsTest < ActiveSupport::TestCase
  fixtures :roles

  def test_view_evms_is_for_members_only
    permission = Redmine::AccessControl.permission(:view_evms)

    assert permission.require_member?
    assert_not_includes permission.actions, "require/member"
    assert_includes permission.actions, "evms/index"
    assert_includes permission.actions, "evmincompletes/index"
    assert_includes permission.actions, "evmoverruns/index"
    assert_includes permission.actions, "evmparenthours/index"
  end

  def test_the_permissions_that_change_records_are_for_members_only
    names = %i[manage_evmbaselines manage_evmsettings manage_project_evmreports]

    names.each do |name|
      assert Redmine::AccessControl.permission(name).require_member?, name
      assert_not_includes Role.non_member.setable_permissions.map(&:name), name
      assert_not_includes Role.anonymous.setable_permissions.map(&:name), name
      assert_includes Role.find(1).setable_permissions.map(&:name), name
    end
  end

  # Redmine refuses the permissions that are not "read" ones in a closed project.
  def test_only_the_permissions_to_view_are_read_permissions
    read = %i[view_evms view_evmbaselines view_project_evmreports]
    write = %i[manage_evmbaselines manage_evmsettings manage_project_evmreports]

    read.each { |name| assert_predicate Redmine::AccessControl.permission(name), :read?, name }
    write.each { |name| assert_not_predicate Redmine::AccessControl.permission(name), :read?, name }
  end

  def test_view_evms_cannot_be_given_to_the_non_member_and_anonymous_roles
    assert_not_includes Role.non_member.setable_permissions.map(&:name), :view_evms
    assert_not_includes Role.anonymous.setable_permissions.map(&:name), :view_evms
    assert_includes Role.find(1).setable_permissions.map(&:name), :view_evms
  end
end
