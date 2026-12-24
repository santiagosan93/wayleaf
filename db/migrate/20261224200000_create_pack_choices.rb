class CreatePackChoices < ActiveRecord::Migration[8.1]
  def change
    create_table :pack_choices do |t|
      t.references :reading_group, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :picture, null: false, foreign_key: { on_delete: :cascade }
      t.timestamps
    end

    add_index :pack_choices, %i[ reading_group_id picture_id ], unique: true
  end
end
