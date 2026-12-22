class CreateGrownUps < ActiveRecord::Migration[8.1]
  def change
    create_table :grown_ups do |t|
      t.string :google_uid, null: false
      t.string :email, null: false
      t.string :name
      t.string :paper_size, null: false, default: "a4"

      t.timestamps
    end

    add_index :grown_ups, :google_uid, unique: true
  end
end
