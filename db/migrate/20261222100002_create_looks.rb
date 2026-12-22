class CreateLooks < ActiveRecord::Migration[8.1]
  def change
    create_table :looks do |t|
      t.references :subject, null: false, foreign_key: true
      t.references :from_chapter, null: false, foreign_key: { to_table: :chapters }
      t.jsonb :design_card, null: false, default: {}

      t.timestamps
    end

    add_index :looks, %i[ subject_id from_chapter_id ], unique: true
  end
end
