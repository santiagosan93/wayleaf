class CreateGrownUpBooks < ActiveRecord::Migration[8.1]
  def change
    create_table :grown_up_books do |t|
      t.references :grown_up, null: false, foreign_key: true
      t.references :book, null: false, foreign_key: true

      t.timestamps
    end

    add_index :grown_up_books, %i[ grown_up_id book_id ], unique: true
  end
end
