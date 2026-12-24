class AddRetryToPictures < ActiveRecord::Migration[8.1]
  def change
    add_column :pictures, :retry_token, :string
    add_column :pictures, :retry_started_at, :datetime
    add_column :pictures, :retry_outcome, :string
  end
end
