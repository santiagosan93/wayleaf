module Sheets
  class Draw
    def self.call(look, age_range)
      new(look, age_range).call
    end

    def initialize(look, age_range)
      @look = look
      @age_range = age_range
    end

    def call
      sheet = @look.sheet_for(@age_range)

      sheet.answer_once(-> { drawn_reply(request_image(prompt.to_s)) }) { |reply| attach_or_refuse(sheet, reply) }
    end

    private

      def prompt
        @prompt ||= Prompt.new(@look, @age_range)
      end

      def request_image(text)
        Ai::Client.new(:reference_sheet).image(prompt: text)
      end

      def drawn_reply(reply)
        return reply unless reply.refused? && prompt.nameless != prompt.to_s

        request_image(prompt.nameless)
      end

      def attach_or_refuse(sheet, reply)
        return sheet.refused! if reply.refused?

        reply.attach_to(sheet.image, "#{@look.subject.key}-#{@age_range}")
        sheet.drawn!
      end
  end
end
