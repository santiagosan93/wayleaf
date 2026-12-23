class CreateSheets < ActiveRecord::Migration[8.1]
  def change
    create_table :sheets do |t|
      t.references :look, null: false, foreign_key: true
      t.string :age_range, null: false
      t.string :status, null: false, default: "pending"

      t.timestamps
    end

    add_index :sheets, %i[ look_id age_range ], unique: true
  end
end
