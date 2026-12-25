class AddOutOfServiceReasonToChapterPacks < ActiveRecord::Migration[8.1]
  def change
    add_column :chapter_packs, :out_of_service_reason, :string
  end
end
