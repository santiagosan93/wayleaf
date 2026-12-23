class CreateSubjects < ActiveRecord::Migration[8.1]
  def change
    create_table :subjects do |t|
      t.references :book, null: false, foreign_key: true
      t.string :kind, null: false
      t.string :key, null: false
      t.string :name, null: false
      t.references :first_chapter, null: false, foreign_key: { to_table: :chapters }

      t.timestamps
    end

    add_index :subjects, %i[ book_id key ], unique: true
  end
end
