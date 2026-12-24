class CreateLeftOutPictures < ActiveRecord::Migration[8.1]
  def change
    create_table :left_out_pictures do |t|
      t.references :reading_group, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :picture, null: false, foreign_key: { on_delete: :cascade }
      t.timestamps
    end

    add_index :left_out_pictures, %i[ reading_group_id picture_id ], unique: true
  end
end
