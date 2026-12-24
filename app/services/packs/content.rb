module Packs
  class Content
    Book = Data.define(:title, :subtitle, :sections, :scoring, :scenes, :coloring, :kid_sections, :notice, :filename)
    Section = Data.define(:label, :steps)
    Step = Data.define(:label, :lines, :cue_words, :points)
    Art = Data.define(:number, :names, :read)
    KidSection = Data.define(:label, :blocks)
    KidBlock = Data.define(:activity, :words, :frame, :grid)
    Written = Data.define(:section, :activity, :label)

    NOTICE = "For family use only. Please don't share or sell.".freeze
    FRAMES = { "draw_what_happens_next" => :drawing, "design_your_own" => :drawing, "comic_strip" => :comic, "puppet_or_mask" => :mask, "listening_bingo" => :bingo }.freeze

    def initialize(reading_group, pack, left_out: reading_group.left_out_picture_ids)
      @reading_group = reading_group
      @pack = pack
      @chapter = pack.chapter
      @left_out = left_out
    end

    def build
      Book.new(
        title: chapter_heading,
        subtitle: "#{@chapter.book.title} · Ages #{AgeRange.label(@pack.age_range)} · #{@reading_group.name}".squish,
        sections: guide_sections,
        scoring: scoring,
        scenes: included.select { |picture| picture.kind == "scene" }.map { |picture| art(picture) },
        coloring: included.find { |picture| picture.kind == "coloring" }&.then { |picture| art(picture) },
        kid_sections: kid_sections,
        notice: NOTICE,
        filename: "#{[ @chapter.book.title, 'chapter', @chapter.position ].join(' ').parameterize}.pdf"
      )
    end

    def chosen
      @chosen ||= ActivitySection::ALL.select { |section| @reading_group.sections.include?(section.key) }.flat_map do |section|
        activities = stored_sections[section.key]&.activities || []

        activities.map { |activity| Written.new(section: section, activity: activity, label: label_of(activity)) }
      end
    end

    def kept
      @kept ||= chosen.reject { |written| references.missing?(written.activity, included.map(&:position)) }
    end

    def dependents(picture)
      chosen.select { |written| references.numbers(written.activity).include?(picture.position) }.map(&:label)
    end

    def needing_some_picture
      chosen.select { |written| references.numbers(written.activity).empty? && references.missing?(written.activity, []) }.map(&:label)
    end

    def pictures
      @pack.pictures.sort_by(&:position)
    end

    private

      def chapter_heading
        title = @chapter.title.squish
        title.match?(/\Achapter\b/i) ? title : "Chapter #{@chapter.position}: #{title}"
      end

      def stored_sections
        @stored_sections ||= @pack.pack_sections.index_by(&:key)
      end

      def included
        @included ||= pictures.select { |picture| picture.drawn? && picture.image.attached? && !@left_out.include?(picture.id) }
      end

      def references
        @references ||= PictureReferences.new(
          scene_numbers: @pack.scene_pictures.pluck("position"),
          coloring_number: @pack.planned_pictures.find { |planned| planned["kind"] == "coloring" }&.fetch("position")
        )
      end

      def label_of(activity)
        ::Activity.find(activity["key"])&.label || activity["key"].humanize
      end

      def guide_sections
        kept.group_by(&:section).map do |section, written|
          Section.new(label: section.label, steps: written.map { |entry| step(entry) })
        end
      end

      def step(written)
        activity = written.activity
        Step.new(label: written.label, lines: parts(activity, "grown_up"), cue_words: activity["cue_words"], points: activity["points"])
      end

      def parts(activity, audience)
        activity["parts"].select { |part| part["audience"] == audience }.pluck("text")
      end

      def scoring
        Scoring.new(@chapter.text, @pack.age_range).paragraph(kept.map(&:activity), @reading_group.score_mode)
      end

      def kid_sections
        kept.group_by(&:section).filter_map do |section, written|
          blocks = written.filter_map { |entry| kid_block(entry) }
          KidSection.new(label: section.label, blocks: blocks) if blocks.any?
        end
      end

      def kid_block(written)
        words = parts(written.activity, "kids")
        frame = FRAMES[written.activity["key"]]
        return if words.empty? && frame.nil?

        KidBlock.new(activity: written.label, words: words, frame: frame, grid: frame == :bingo ? written.activity["cue_words"] : [])
      end

      def art(picture)
        Art.new(number: picture.position, names: picture.plan.fetch("names", []), read: -> { picture.image.download })
      end
  end
end
