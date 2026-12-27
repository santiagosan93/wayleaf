class AddMadeAtToChapterPacks < ActiveRecord::Migration[8.1]
  MARK_FINISHED_PACKS = <<~SQL.freeze
    UPDATE chapter_packs
    SET made_at = CURRENT_TIMESTAMP
    WHERE jsonb_typeof(scene_plan -> 'scenes') = 'array'
      AND NOT EXISTS (
        SELECT 1
        FROM jsonb_array_elements(
          (scene_plan -> 'scenes') ||
          CASE WHEN jsonb_typeof(scene_plan -> 'coloring') = 'object' THEN jsonb_build_array(scene_plan -> 'coloring') ELSE '[]'::jsonb END
        ) AS planned
        WHERE NOT EXISTS (
          SELECT 1 FROM pictures
          WHERE pictures.chapter_pack_id = chapter_packs.id
            AND pictures.position = (planned ->> 'position')::integer
            AND pictures.status IN ('drawn', 'refused')
        )
      )
      AND NOT EXISTS (
        SELECT 1
        FROM unnest(chapter_packs.requested_sections) AS requested(key)
        WHERE NOT EXISTS (
          SELECT 1 FROM pack_sections
          WHERE pack_sections.chapter_pack_id = chapter_packs.id
            AND pack_sections.key = requested.key
            AND pack_sections.status IN ('written', 'refused')
        )
      )
  SQL

  def change
    add_column :chapter_packs, :made_at, :datetime

    reversible do |direction|
      direction.up { execute MARK_FINISHED_PACKS }
    end
  end
end
