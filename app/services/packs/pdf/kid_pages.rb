module Packs
  class Pdf
    class KidPages
      FRAME_HEIGHTS = { drawing: 300, comic: 340, mask: 330 }.freeze
      BINGO_COLUMNS = 3
      BINGO_CELL = 84
      WORD_SIZE = 20

      def initialize(page, content)
        @page = page
        @content = content
      end

      def draw
        @content.scenes.each { |art| scene_page(art) }
        coloring_page(@content.coloring) if @content.coloring
        activity_pages
      end

      private

        attr_reader :page

        def pdf
          page.pdf
        end

        def scene_page(art)
          pdf.start_new_page
          page.heading("Picture #{art.number}", 22, align: :center)
          pdf.move_down 14
          picture(art, pdf.cursor)
        end

        def coloring_page(art)
          pdf.start_new_page
          names = art.names.join("      ")
          below = page.heading_height(names, WORD_SIZE, width: pdf.bounds.width)
          picture(art, pdf.cursor - below - 18)
          pdf.move_down 16
          page.heading(names, WORD_SIZE, align: :center)
        end

        def picture(art, height)
          pdf.image(StringIO.new(embeddable(art.read.call)), fit: [ pdf.bounds.width, height ], position: :center)
        rescue Prawn::Errors::UnsupportedImageType, Vips::Error, ActiveStorage::FileNotFoundError
          raise UnreadablePicture, art.number
        end

        def embeddable(bytes)
          return bytes if bytes.start_with?("\xFF\xD8".b)

          Vips::Image.new_from_buffer(bytes, "").write_to_buffer(".png")
        end

        def activity_pages
          return if @content.kid_sections.empty?

          pdf.start_new_page
          @content.kid_sections.each { |section| section_block(section) }
        end

        def keep(height)
          pdf.start_new_page if pdf.cursor < height
        end

        def section_block(section)
          keep(130)
          page.heading(section.label, 19)
          pdf.move_down 8
          section.blocks.each { |block| activity_block(block) }
          pdf.move_down 6
        end

        def activity_block(block)
          keep(70)
          page.muted { page.text(block.activity, size: 10) }
          pdf.move_down 3
          block.words.each { |word| page.text(word, size: WORD_SIZE, leading: 3) }
          pdf.move_down 6
          frame(block) if block.frame
          pdf.move_down 10
        end

        def frame(block)
          return bingo(block.grid) if block.frame == :bingo

          height = FRAME_HEIGHTS.fetch(block.frame)
          keep(height + 4)
          top = pdf.cursor
          pdf.stroke_color Page::INK
          pdf.line_width 1.5
          send(block.frame, top, height)
          pdf.move_cursor_to top - height
        end

        def drawing(top, height)
          pdf.stroke_rounded_rectangle [ 0, top ], pdf.bounds.width, height, 12
        end

        def comic(top, height)
          width = (pdf.bounds.width - 10) / 2
          panel = (height - 10) / 2

          [ [ 0, top ], [ width + 10, top ], [ 0, top - panel - 10 ], [ width + 10, top - panel - 10 ] ].each do |left, high|
            pdf.stroke_rounded_rectangle [ left, high ], width, panel, 8
            pdf.stroke_ellipse [ left + (width * 0.36), high - 34 ], width * 0.28, 22
          end
        end

        def mask(top, height)
          middle = pdf.bounds.width / 2
          centre = top - (height / 2)

          pdf.dash(6, space: 4)
          pdf.stroke_ellipse [ middle, centre ], 135, (height / 2) - 4
          pdf.stroke_ellipse [ middle - 50, centre + 30 ], 26, 17
          pdf.stroke_ellipse [ middle + 50, centre + 30 ], 26, 17
          pdf.undash
        end

        def bingo(words)
          width = pdf.bounds.width / BINGO_COLUMNS
          rows = words.each_slice(BINGO_COLUMNS).to_a
          rows << [] while rows.size < BINGO_COLUMNS

          rows.each { |row| bingo_row(row, width) }
        end

        def bingo_row(words, width)
          tallest = words.map { |word| page.height_of(word, width: width - 12, size: 16) }.max.to_f
          height = [ BINGO_CELL, tallest + 24 ].max
          keep(height)
          top = pdf.cursor
          pdf.stroke_color Page::INK
          pdf.line_width 1.5

          BINGO_COLUMNS.times do |column|
            pdf.stroke_rectangle [ column * width, top ], width, height
            cell(words[column], column * width, top, width, height) if words[column]
          end

          pdf.move_cursor_to top - height
        end

        def cell(word, left, top, width, height)
          pdf.text_box(page.clean(word), at: [ left + 6, top - 6 ], width: width - 12, height: height - 12, align: :center, valign: :center, size: 16)
        end
    end
  end
end
