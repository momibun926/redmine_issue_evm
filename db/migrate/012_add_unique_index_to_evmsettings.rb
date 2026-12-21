# A project has at most one EVM setting. Until now only the setting page kept
# it so (it opens the existing setting instead of making a new one), and two
# settings could still be saved at the same time. Make the index on
# evmsettings.project_id (009_add_indexes.rb) unique, so that the database
# keeps it so too.
#
# The migration stops, and changes nothing, when a project already has two or
# more settings: it does not choose which one to delete. Delete the extra ones
# by hand and migrate again (see the error message).
class AddUniqueIndexToEvmsettings < ActiveRecord::Migration[8.1]
  def up
    raise ActiveRecord::MigrationError, duplicate_message if duplicate_project_ids.any?

    remove_index :evmsettings, :project_id, if_exists: true
    add_index :evmsettings, :project_id, unique: true
  end

  def down
    remove_index :evmsettings, :project_id, if_exists: true
    add_index :evmsettings, :project_id
  end

  private

  # Projects that have two or more settings.
  #
  # @return [Array<Integer>] project ids
  def duplicate_project_ids
    select_values(<<~SQL.squish)
      SELECT project_id FROM evmsettings
      WHERE project_id IS NOT NULL
      GROUP BY project_id HAVING COUNT(*) > 1
    SQL
  end

  def duplicate_message
    <<~MESSAGE
      A project has two or more EVM settings (project_id: #{duplicate_project_ids.join(', ')}).
      Keep one setting for each project, delete the others, and migrate again.
      The settings of a project: SELECT * FROM evmsettings WHERE project_id = <project_id>;
    MESSAGE
  end
end
