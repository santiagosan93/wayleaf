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
      sheet = find_or_create_sheet

      sheet.with_lock do
        next sheet if sheet.finished?

        reply = drawn_reply(request_image(prompt.to_s))
        attach_or_refuse(sheet, reply)
        sheet
      end
    end

    private

      def prompt
        @prompt ||= Prompt.new(@look, @age_range)
      end

      def find_or_create_sheet
        @look.sheets.find_or_create_by!(age_range: @age_range)
      rescue ActiveRecord::RecordNotUnique
        @look.sheets.find_by!(age_range: @age_range)
      rescue ActiveRecord::RecordInvalid => error
        raise unless error.record.errors.of_kind?(:age_range, :taken)

        @look.sheets.find_by!(age_range: @age_range)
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

        content_type = reply.content_type || "image/png"
        extension = MiniMime.lookup_by_content_type(content_type)&.extension || "png"
        sheet.image.attach(io: StringIO.new(reply.content), filename: "#{@look.subject.key}-#{@age_range}.#{extension}", content_type: content_type)
        sheet.drawn!
      end
  end
end
