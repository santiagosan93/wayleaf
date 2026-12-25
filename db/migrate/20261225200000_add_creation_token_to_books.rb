class AddCreationTokenToBooks < ActiveRecord::Migration[8.1]
  def change
    add_column :books, :creation_token, :string
    add_index :books, %i[ uploader_id creation_token ], unique: true
  end
end
