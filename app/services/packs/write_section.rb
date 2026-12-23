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

      section.with_lock do
        next section if section.finished?

        activities = write
        activities ? section.update!(activities: activities, status: :written) : section.refused!
        section
      end
    end

    private

      def eligible
        @eligible ||= Activity.for(section: @key, age_range: @pack.age_range, chapter_position: @chapter.position)
      end

      def write
        return [] if eligible.empty?

        prompt = SectionPrompt.new(@pack, @key, eligible)
        reply = Ai::Client.new(:pack_section).text(prompt: prompt.to_s, schema: SectionSchema.build(eligible.map(&:key)))
        return if reply.refused?

        SectionActivities.new(@pack, eligible).call(reply.content["activities"]).presence
      end
  end
end
