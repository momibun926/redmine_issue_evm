# Remove the columns that nothing reads:
#
# * evmbaselines.state: held "current" or "old" in the language of who saved it.
#   The list of the baselines tells it when it is shown.
# * evmbaselines.update_id: never written.
# * project_evmreports.create_user_id: the same user as author_id.
#
# The reports written before author_id was added (008) have only create_user_id,
# so it is copied to author_id before the column is removed.
#
# Rolling back adds the columns again, with create_user_id filled from author_id.
# The values of state are not restored.
class RemoveUnusedColumns < ActiveRecord::Migration[8.1]
  def up
    if column_exists?(:project_evmreports, :create_user_id)
      execute "UPDATE project_evmreports SET author_id = create_user_id WHERE author_id IS NULL"
      remove_column :project_evmreports, :create_user_id
    end
    remove_column :evmbaselines, :update_id if column_exists?(:evmbaselines, :update_id)
    remove_column :evmbaselines, :state if column_exists?(:evmbaselines, :state)
  end

  def down
    add_column :evmbaselines, :state, :string unless column_exists?(:evmbaselines, :state)
    add_column :evmbaselines, :update_id, :integer unless column_exists?(:evmbaselines, :update_id)
    return if column_exists?(:project_evmreports, :create_user_id)

    add_column :project_evmreports, :create_user_id, :integer
    execute "UPDATE project_evmreports SET create_user_id = author_id"
  end
end
