class CreateReadingGroups < ActiveRecord::Migration[8.1]
  def change
    create_table :reading_groups do |t|
      t.references :grown_up_book, null: false, foreign_key: true
      t.string :name, null: false
      t.string :age_range, null: false
      t.string :score_mode, null: false, default: "everyone"
      t.string :sections, array: true, null: false, default: []

      t.timestamps
    end
  end
end
