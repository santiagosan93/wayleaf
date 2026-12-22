class RemoveLockVersionFromReadingGroups < ActiveRecord::Migration[8.1]
  def change
    remove_column :reading_groups, :lock_version, :integer, null: false, default: 0
  end
end
