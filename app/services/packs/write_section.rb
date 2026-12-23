module Packs
  class WriteSection
    def self.call(pack, key)
      new(pack, key).call
    end

    def initialize(pack, key)
      @pack = pack
      @key = key
      @chapter = pack.chapter
    end

    def call
      section = @pack.section_for(@key)

      section.answer_once(-> { write }) do |activities|
        activities ? section.update!(activities: activities, status: :written) : section.refused!
      end
    end

    private

      def eligible
        @eligible ||= Activity.for(section: @key, age_range: @pack.age_range, available: available)
      end

      def available
        {
          earlier_chapter: @chapter.position > 1,
          later_chapter: !@chapter.last?,
          new_character: @chapter.new_characters.exists?,
          opening_picture: @pack.scene_pictures(opening: true).any?,
          scene_picture: @pack.scene_pictures.any?
        }
      end

      def write
        return [] if eligible.empty?

        prompt = SectionPrompt.new(@pack, @key, eligible)
        reply = Ai::Client.new(:pack_section).text(prompt: prompt.to_s, schema: SectionSchema.build(eligible.map(&:key)))
        return if reply.refused?

        activities = SectionActivities.new(@pack, eligible).call(reply.content["activities"])
        raise Ai::Error, "the section reply had no usable activity" if activities.empty?

        activities
      end
  end
end
