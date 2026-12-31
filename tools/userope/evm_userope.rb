# Data for checking the screens by hand (user operation).
#
# EvmUserope::Seeder makes the project anew, with the issues around the day it
# is run, and EvmUserope::FullSeeder another one with every case in it. Used by the
# rake tasks in lib/tasks/evm_userope.rake (development only).
module EvmUserope
  # Identifier of the project the data is made in
  PROJECT_IDENTIFIER = "evm-userope".freeze
  # Identifier of the project with every case (FullSeeder)
  FULL_PROJECT_IDENTIFIER = "evm-userope-full".freeze
  # Start of the name of the roles FullSeeder adds
  ROLE_NAME = "Userope role".freeze
  # Login of the assignees (the users that start with it are deleted by cleanup!)
  ASSIGNEE_LOGIN = "evm-userope-user".freeze
  # Start of the name of the trackers added when Redmine has too few
  TRACKER_NAME = "Userope tracker".freeze

  module_function

  # The project of the data.
  #
  # @param [String] identifier identifier of the project
  # @return [Project] project (nil when it is not made)
  def project(identifier = PROJECT_IDENTIFIER)
    Project.find_by(identifier: identifier)
  end

  # Delete the project, with its issues, time entries and the records of the
  # plugin (see EvmProjectPatch). The users and the trackers are kept.
  #
  # @param [String] identifier identifier of the project
  # @return [Project, nil] the deleted project (nil when there was none)
  def delete_project!(identifier = PROJECT_IDENTIFIER)
    proj = project(identifier)
    Mailer.with_deliveries(false) { proj&.destroy }
    proj
  end

  # Delete everything the tool made: the two projects, their users, and the added
  # trackers and roles (those that another project uses are kept).
  #
  # @return [Array<Project>] the deleted projects
  def cleanup!
    projects = [PROJECT_IDENTIFIER, FULL_PROJECT_IDENTIFIER].filter_map { |identifier| delete_project!(identifier) }
    Mailer.with_deliveries(false) do
      User.where("login LIKE ?", "#{ASSIGNEE_LOGIN}-%").find_each(&:destroy)
    end
    Tracker.where("name LIKE ?", "#{TRACKER_NAME} %").find_each do |tracker|
      tracker.destroy unless Issue.exists?(tracker_id: tracker.id)
    end
    Role.where("name LIKE ?", "#{ROLE_NAME} %").find_each do |role|
      role.destroy unless role.members.exists?
    end
    projects
  end
end
