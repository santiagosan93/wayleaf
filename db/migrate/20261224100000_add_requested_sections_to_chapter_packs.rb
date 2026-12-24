class AddRequestedSectionsToChapterPacks < ActiveRecord::Migration[8.1]
  def change
    add_column :chapter_packs, :requested_sections, :string, array: true, null: false, default: []
  end
end
