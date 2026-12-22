class CreateChapters < ActiveRecord::Migration[8.1]
  def change
    create_table :chapters do |t|
      t.references :book, null: false, foreign_key: true
      t.integer :position, null: false
      t.string :title, null: false
      t.text :text, null: false, default: ""
      t.jsonb :analysis
      t.datetime :analyzed_at

      t.timestamps
    end

    add_index :chapters, %i[ book_id position ], unique: true
  end
end
