class AddAttemptsToInFlightRows < ActiveRecord::Migration[8.1]
  def change
    add_column :pack_sections, :attempts, :integer, null: false, default: 0
    add_column :pictures, :attempts, :integer, null: false, default: 0
    add_column :sheets, :attempts, :integer, null: false, default: 0
  end
end
