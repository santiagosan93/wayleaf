class CreateBooks < ActiveRecord::Migration[8.1]
  def change
    create_table :books do |t|
      t.string :title, null: false
      t.string :author
      t.integer :gutenberg_id
      t.references :uploader, null: false, foreign_key: { to_table: :grown_ups }
      t.datetime :chapters_approved_at

      t.timestamps
    end

    add_index :books, :gutenberg_id, unique: true, where: "gutenberg_id IS NOT NULL"
  end
end
