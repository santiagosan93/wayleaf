module Packs
  class Pdf
    class Page
      SIZES = { "a4" => "A4", "letter" => "LETTER" }.freeze
      SIDE = 45
      MARGINS = [ 62, SIDE, 48, SIDE ].freeze
      INK = "1F2A24"
      MUTED = "4F5A53"
      LINE = "C5CEC4"
      ACCENT = "2F6B4F"
      SOFT = "E4EFE7"
      FONTS = Rails.root.join("vendor/fonts")
      INVISIBLE = /[\u200B-\u200F\u2060\uFEFF\uFE00-\uFE0F]|[[:cntrl:]&&[^\n]]/
      MISSING = "?"

      def self.character_maps
        @character_maps ||= %w[ Inter-Regular Literata-SemiBold ].map { |name| TTFunk::File.open(FONTS.join("#{name}.ttf").to_s).cmap.unicode.first }
      end

      attr_reader :pdf, :replaced

      def initialize(paper_size, title)
        @replaced = Set.new
        @pdf = Prawn::Document.new(page_size: SIZES.fetch(paper_size), margin: MARGINS)
        register_fonts
        @pdf.state.store.info.data[:Title] = Prawn::Core::LiteralString.new(clean(title)) if defined?(Prawn::Core)
      end

      def count
        pdf.page_count
      end

      def clean(string)
        string.to_s.unicode_normalize(:nfc).tr("\t", " ").gsub(INVISIBLE, "").gsub(/[^\n]/) { |character| printable(character) }
      end

      def text(string, **options)
        pdf.text(clean(string), **options)
      end

      def formatted(fragments, **options)
        pdf.formatted_text(fragments.map { |fragment| fragment.merge(text: clean(fragment[:text])) }, **options)
      end

      def heading(string, size, **options)
        pdf.font("Literata") { text(string, size: size, leading: 2, **options) }
      end

      def height_of(string, **options)
        pdf.height_of(clean(string), **options)
      end

      def heading_height(string, size, **options)
        height = 0
        pdf.font("Literata") { height = height_of(string, size: size, leading: 2, **options) }
        height
      end

      def muted
        pdf.fill_color MUTED
        yield
        pdf.fill_color INK
      end

      def decorate(guide_pages:, notice:)
        (1..count).each do |number|
          pdf.go_to_page(number)

          pdf.canvas do
            badge(number <= guide_pages ? "For the grown-up" : "For the kids")
            footer(notice)
          end
        end
      end

      private

        def register_fonts
          pdf.font_families.update(
            "Literata" => { normal: FONTS.join("Literata-SemiBold.ttf").to_s, bold: FONTS.join("Literata-SemiBold.ttf").to_s },
            "Inter" => { normal: FONTS.join("Inter-Regular.ttf").to_s, bold: FONTS.join("Inter-SemiBold.ttf").to_s }
          )
          pdf.fallback_fonts([ "Inter", "Literata" ])
          pdf.font "Inter"
          pdf.fill_color INK
        end

        def printable(character)
          return character if self.class.character_maps.any? { |map| map[character.ord].to_i.positive? }

          replaced << character
          MISSING
        end

        def badge(label)
          top = pdf.bounds.top - 22

          pdf.font("Inter", style: :bold) do
            width = pdf.width_of(label, size: 9) + 22
            pdf.fill_color SOFT
            pdf.stroke_color ACCENT
            pdf.line_width 1.2
            pdf.fill_and_stroke_rounded_rectangle [ SIDE, top ], width, 19, 9.5
            pdf.fill_color INK
            pdf.draw_text label, at: [ SIDE + 11, top - 13 ], size: 9
          end
        end

        def footer(notice)
          pdf.stroke_color LINE
          pdf.line_width 0.75
          pdf.stroke_horizontal_line SIDE, pdf.bounds.right - SIDE, at: 36
          pdf.fill_color MUTED
          pdf.draw_text notice, at: [ (pdf.bounds.width - pdf.width_of(notice, size: 8.5)) / 2, 22 ], size: 8.5
          pdf.fill_color INK
        end
    end
  end
end
