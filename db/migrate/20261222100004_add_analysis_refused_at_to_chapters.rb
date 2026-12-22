class AddAnalysisRefusedAtToChapters < ActiveRecord::Migration[8.1]
  def change
    add_column :chapters, :analysis_refused_at, :datetime
  end
end
