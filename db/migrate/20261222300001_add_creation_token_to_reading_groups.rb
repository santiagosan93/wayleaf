class AddCreationTokenToReadingGroups < ActiveRecord::Migration[8.1]
  def change
    add_column :reading_groups, :creation_token, :string
    up_only { execute "UPDATE reading_groups SET creation_token = gen_random_uuid()" }
    change_column_null :reading_groups, :creation_token, false
    add_index :reading_groups, %i[ grown_up_book_id creation_token ], unique: true
  end
end
