module Packs
  class PlanScenes
    MOST_SCENES = 5
    OPENING_SCENES = 2
    COLORING_AGE_RANGES = %w[ 4_5 6_7 ].freeze
    NOTHING_TO_DRAW = { "scenes" => [] }.freeze

    def self.call(pack)
      new(pack).call
    end

    def initialize(pack)
      @pack = pack
      @cast = Cast.new(pack.chapter)
    end

    def call
      @pack.with_lock do
        next @pack if @pack.planned?

        @pack.update!(scene_plan: plan)
        @pack
      end
    end

    private

      def plan
        return NOTHING_TO_DRAW if @cast.empty?

        prompt = ScenePrompt.new(@pack, @cast)
        reply = Ai::Client.new(:scene_plan).text(prompt: prompt.to_s, schema: SceneSchema.build(@cast.keys, coloring: prompt.coloring?))
        reply.refused? ? NOTHING_TO_DRAW : build(reply.content)
      end

      def build(content)
        scenes = Array(content["scenes"]).filter_map { |scene| shown(scene, @cast.keys) }.first(MOST_SCENES)
        raise Ai::Error, "the scene plan had no usable scene" if scenes.empty?

        scenes.each.with_index(1) { |scene, position| scene["position"] = position }
        mark_opening(scenes)
        plan = { "scenes" => scenes }
        plan["coloring"] = coloring(content["coloring"], scenes.size + 1) if COLORING_AGE_RANGES.include?(@pack.age_range)
        plan.compact
      end

      def shown(entry, allowed)
        keys = (Array(entry["subject_keys"]) & allowed).uniq
        moment = entry["moment"].to_s.squish
        return if keys.empty? || moment.blank?

        { "moment" => moment, "subject_keys" => keys, "names" => keys.map { |key| @cast.name_for(key) }, "opening" => entry["opening"] == true }
      end

      def mark_opening(scenes)
        scenes.each.with_index { |scene, index| scene["opening"] = false if index >= OPENING_SCENES }
        scenes.first["opening"] = true if scenes.none? { |scene| scene["opening"] }
      end

      def coloring(entry, position)
        characters = @cast.keys.select { |key| @cast.kind_of(key) == "character" }
        page = entry && shown(entry, characters)
        page&.merge("position" => position, "opening" => false)
      end
  end
end
