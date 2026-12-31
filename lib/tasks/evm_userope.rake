# Data for checking the screens by hand (development only).
#
#   bundle exec rake redmine_issue_evm:userope:create RAILS_ENV=development
#   bundle exec rake redmine_issue_evm:userope:create_full RAILS_ENV=development
#   bundle exec rake redmine_issue_evm:userope:cleanup RAILS_ENV=development
# The classes live in tools/userope (they are a tool, not a part of the plugin), so they are
# not autoloaded: this file loads them.
module EvmUseropeTasks
  module_function

  # Load the classes of the tool, once Redmine's own classes are there.
  def load_classes
    %w[evm_userope seeder full_seeder].each do |name|
      require File.expand_path("../../tools/userope/#{name}", __dir__)
    end
  end
end

namespace :redmine_issue_evm do
  namespace :userope do
    desc "Make the project evm-userope anew, for checking the screens (DATE=YYYY-MM-DD to use another day)"
    task create: :environment do
      abort "Do not run it in production." if Rails.env.production?

      EvmUseropeTasks.load_classes

      today = ENV["DATE"].presence&.then { |date| Date.iso8601(date) }
      project = EvmUserope::Seeder.new(today: today).run
      issues = Issue.where(project_id: project.id)
      puts "Made #{project.identifier}: #{issues.count} issues (#{issues.open(false).count} closed), " \
           "#{issues.minimum(:start_date)} to #{issues.maximum(:due_date)}."
    end

    desc "Make the project evm-userope-full anew, with every case to check (DATE=..., PASSWORD=...)"
    task create_full: :environment do
      abort "Do not run it in production." if Rails.env.production?

      EvmUseropeTasks.load_classes

      today = ENV["DATE"].presence&.then { |date| Date.iso8601(date) }
      seeder = EvmUserope::FullSeeder.new(today: today, password: ENV["PASSWORD"].presence)
      project = seeder.run
      puts "Made #{project.identifier}: #{Issue.where(project_id: project.id).count} issues."
      logins = EvmUserope::FullSeeder::MEMBERS.keys.map { |key| "#{EvmUserope::ASSIGNEE_LOGIN}-#{key}" }
      puts "Users to check the permissions with: #{logins.join(', ')} (password: #{seeder.password})"
    end

    desc "Delete the projects of userope, their users and the added trackers and roles"
    task cleanup: :environment do
      abort "Do not run it in production." if Rails.env.production?

      EvmUseropeTasks.load_classes

      puts(EvmUserope.cleanup!.any? ? "Deleted." : "There is no project of userope.")
    end
  end
end
