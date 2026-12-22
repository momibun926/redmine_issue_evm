# Data for checking the screens by hand (user operation).
#
# EvmUserope::Seeder makes the project anew, with the issues around the day it
# is run. Used by the rake tasks in lib/tasks/evm_userope.rake (development only).
module EvmUserope
  # Identifier of the project the data is made in
  PROJECT_IDENTIFIER = "evm-userope".freeze
  # Login of the assignees (the users that start with it are deleted by cleanup!)
  ASSIGNEE_LOGIN = "evm-userope-user".freeze
  # Start of the name of the trackers added when Redmine has too few
  TRACKER_NAME = "Userope tracker".freeze

  module_function

  # The project of the data.
  #
  # @return [Project] project (nil when it is not made)
  def project
    Project.find_by(identifier: PROJECT_IDENTIFIER)
  end

  # Delete the project, with its issues, time entries and the records of the
  # plugin (see EvmProjectPatch). The users and the trackers are kept.
  #
  # @return [Project, nil] the deleted project (nil when there was none)
  def delete_project!
    proj = project
    Mailer.with_deliveries(false) { proj&.destroy }
    proj
  end

  # Delete everything the tool made: the project, the assignees and the added
  # trackers (a tracker that issues of another project use is kept).
  #
  # @return [Project, nil] the deleted project (nil when there was none)
  def cleanup!
    proj = delete_project!
    Mailer.with_deliveries(false) do
      User.where("login LIKE ?", "#{ASSIGNEE_LOGIN}-%").find_each(&:destroy)
    end
    Tracker.where("name LIKE ?", "#{TRACKER_NAME} %").find_each do |tracker|
      tracker.destroy unless Issue.exists?(tracker_id: tracker.id)
    end
    proj
  end
end
