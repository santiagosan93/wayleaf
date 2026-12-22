class AddLockVersionToReadingGroups < ActiveRecord::Migration[8.1]
  def change
    add_column :reading_groups, :lock_version, :integer, null: false, default: 0
  end
end
