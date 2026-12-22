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

        image = request_image(prompt.to_s) || (request_image(prompt.nameless) if prompt.nameless != prompt.to_s)
        attach_or_refuse(sheet, image)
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
      end

      def request_image(text)
        Ai::Client.new(:reference_sheet).image(prompt: text).content
      end

      def attach_or_refuse(sheet, image)
        return sheet.refused! unless image

        sheet.image.attach(io: StringIO.new(image), filename: "#{@look.subject.key}-#{@age_range}.png", content_type: "image/png")
        sheet.drawn!
      end
  end
end
