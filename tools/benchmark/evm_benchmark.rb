# Measurement of the EVM calculation with many issues.
#
# EvmBenchmark::Seeder makes a project of its own with many issues, and
# EvmBenchmark::Runner measures the calculations of the pages with it.
# Used by the rake tasks in lib/tasks/evm_benchmark.rake (development only).
module EvmBenchmark
  # Identifier of the project the data is made in
  PROJECT_IDENTIFIER = "evm-benchmark".freeze

  module_function

  # The project of the benchmark data.
  #
  # @return [Project] project (nil when it is not made)
  def project
    Project.find_by(identifier: PROJECT_IDENTIFIER)
  end

  # Number of the SQL queries, the time and the CPU time of a block.
  # The queries Rails answers from its own cache and those of the schema are
  # not counted.
  #
  # @return [Hash] queries, wall (ms) and cpu (ms)
  def measure
    queries = 0
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      queries += 1 unless payload[:name] == "SCHEMA" || payload[:cached]
    end
    cpu = Process.clock_gettime(Process::CLOCK_PROCESS_CPUTIME_ID)
    wall = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    yield
    { queries: queries,
      wall: ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - wall) * 1000).round,
      cpu: ((Process.clock_gettime(Process::CLOCK_PROCESS_CPUTIME_ID) - cpu) * 1000).round }
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  # Delete the project of the benchmark data, with its issues, time entries
  # and the records of the plugin (see EvmProjectPatch), and the users who were
  # its assignees.
  #
  # @return [Project, nil] the deleted project (nil when there was none)
  def cleanup!
    proj = project
    Mailer.with_deliveries(false) do
      proj&.destroy
      User.where("login LIKE ?", "#{Seeder::ASSIGNEE_LOGIN}-%").find_each(&:destroy)
    end
    proj
  end
end
