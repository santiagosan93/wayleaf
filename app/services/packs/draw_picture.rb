module Packs
  class DrawPicture
    MOST_REFERENCES = 6

    def self.call(pack, position)
      new(pack, position).call
    end

    def initialize(pack, position)
      @pack = pack
      @planned = pack.planned_pictures.find { |entry| entry["position"] == position }
    end

    def call
      return unless @planned

      picture = @pack.picture_for(@planned)

      picture.answer_once(-> { reply }) { |answer| attach_or_refuse(picture, answer) }
    end

    def reply
      drawn_reply(request_image(prompt.to_s))
    end

    def attach(picture, answer)
      answer.attach_to(picture.image, "#{@pack.chapter.book_id}-#{@pack.chapter.position}-#{@pack.age_range}-#{picture.position}")
      picture.drawn!
    end

    private

      def prompt
        @prompt ||= PicturePrompt.new(@pack, @planned, looks, referenced.map(&:first))
      end

      def looks
        @looks ||= begin
          cast = Cast.new(@pack.chapter)
          @planned["subject_keys"].filter_map { |key| cast.look_for(key) }
        end
      end

      def referenced
        @referenced ||= looks.select { |look| drawn_sheets[look.id]&.image&.attached? }.first(MOST_REFERENCES).map do |look|
          image = drawn_sheets[look.id].image
          [ look, Ai::Reference.new(bytes: image.download, content_type: image.content_type) ]
        end
      end

      def drawn_sheets
        @drawn_sheets ||= Sheet.drawn.where(look: looks, age_range: @pack.age_range).with_attached_image.index_by(&:look_id)
      end

      def request_image(text)
        Ai::Client.new(:picture).image(prompt: text, references: referenced.map(&:last))
      end

      def drawn_reply(reply)
        return reply unless reply.refused? && prompt.nameless != prompt.to_s

        request_image(prompt.nameless)
      end

      def attach_or_refuse(picture, reply)
        reply.refused? ? picture.refused! : attach(picture, reply)
      end
  end
end
