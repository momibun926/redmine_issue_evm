# Measurement of the EVM calculation with many issues (development only).
#
#   bundle exec rake redmine_issue_evm:benchmark:seed[1000] RAILS_ENV=development
#   bundle exec rake redmine_issue_evm:benchmark:run RAILS_ENV=development
#   bundle exec rake redmine_issue_evm:benchmark:stages RAILS_ENV=development
#   bundle exec rake redmine_issue_evm:benchmark:cleanup RAILS_ENV=development
# The classes live in tools/benchmark (they are a tool, not a part of the plugin), so they are
# not autoloaded: this file loads them. It stays here because Redmine reads the rake tasks of a
# plugin only from lib/tasks.
module EvmBenchmarkTasks
  module_function

  # Load the classes of the benchmark. Not when rake reads this file: they use Redmine's own
  # classes, which are there only once the :environment task has run.
  def load_classes
    %w[evm_benchmark seeder runner stage_runner].each do |name|
      require File.expand_path("../../tools/benchmark/#{name}", __dir__)
    end
  end
end

namespace :redmine_issue_evm do
  namespace :benchmark do
    desc "Make the project evm-benchmark with many issues (default 1000)"
    task :seed, [:issues] => :environment do |_task, args|
      abort "Do not run it in production." if Rails.env.production?

      EvmBenchmarkTasks.load_classes

      count = (args[:issues] || 1000).to_i
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      project = EvmBenchmark::Seeder.new(count).run
      seconds = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).round
      puts "Made #{project.identifier}: #{Issue.where(project_id: project.id).count} issues in #{seconds} s."
    end

    desc "Measure the calculations of the EVM pages with the project evm-benchmark (REPEAT=3)"
    task run: :environment do
      abort "Do not run it in production." if Rails.env.production?

      EvmBenchmarkTasks.load_classes

      EvmBenchmark::Runner.new(repeat: (ENV["REPEAT"] || EvmBenchmark::Runner::REPEAT).to_i).run
    end

    desc "Measure the steps of the main page one by one (HOLIDAYS=on/off BASELINE=yes/no REPEAT=3)"
    task stages: :environment do
      abort "Do not run it in production." if Rails.env.production?

      EvmBenchmarkTasks.load_classes

      EvmBenchmark::StageRunner.new(repeat: (ENV["REPEAT"] || EvmBenchmark::Runner::REPEAT).to_i,
                                    holidays: ENV["HOLIDAYS"] != "off",
                                    baseline: ENV["BASELINE"] != "no").run
    end

    desc "Delete the project evm-benchmark and everything in it"
    task cleanup: :environment do
      abort "Do not run it in production." if Rails.env.production?

      EvmBenchmarkTasks.load_classes

      puts(EvmBenchmark.cleanup! ? "Deleted." : "There is no project #{EvmBenchmark::PROJECT_IDENTIFIER}.")
    end
  end
end
