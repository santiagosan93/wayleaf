class CreateChapterPacks < ActiveRecord::Migration[8.1]
  def change
    create_table :chapter_packs do |t|
      t.references :chapter, null: false, foreign_key: true
      t.string :age_range, null: false
      t.jsonb :scene_plan

      t.timestamps
    end

    add_index :chapter_packs, %i[ chapter_id age_range ], unique: true

    create_table :pictures do |t|
      t.references :chapter_pack, null: false, foreign_key: true
      t.integer :position, null: false
      t.string :kind, null: false
      t.jsonb :plan, null: false, default: {}
      t.string :status, null: false, default: "pending"

      t.timestamps
    end

    add_index :pictures, %i[ chapter_pack_id position ], unique: true

    create_table :pack_sections do |t|
      t.references :chapter_pack, null: false, foreign_key: true
      t.string :key, null: false
      t.jsonb :activities, null: false, default: []
      t.string :status, null: false, default: "pending"

      t.timestamps
    end

    add_index :pack_sections, %i[ chapter_pack_id key ], unique: true
  end
end
