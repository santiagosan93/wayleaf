module Packs
  class Pdf
    class Guide
      ONE_PAGE_LAYOUTS = [ [ 1, 10.5 ], [ 1, 9.5 ], [ 2, 10 ], [ 2, 9.5 ], [ 2, 9 ] ].freeze
      LONGER_LAYOUT = [ 2, 10 ].freeze
      NOTHING_CHOSEN = "There are no activities in this pack. Read the chapter and enjoy the pictures together.".freeze
      BOX_PADDING = 9
      KEEP_WITH_HEADING = 62

      def self.fitted(content, paper_size)
        ONE_PAGE_LAYOUTS.each do |columns, size|
          guide = drawn(content, paper_size, columns, size)
          return guide if guide.page.count == 1
        end

        drawn(content, paper_size, *LONGER_LAYOUT)
      end

      def self.drawn(content, paper_size, columns, size)
        guide = new(content, paper_size, columns: columns, size: size)
        guide.draw
        guide
      end

      attr_reader :page, :columns, :size

      def initialize(content, paper_size, columns:, size:)
        @content = content
        @page = Page.new(paper_size, content.title)
        @columns = columns
        @size = size
      end

      def draw
        opening
        return body if columns == 1

        pdf.column_box([ 0, pdf.cursor ], columns: columns, spacer: 18, width: pdf.bounds.width, height: pdf.cursor, reflow_margins: true) { body }
      end

      private

        def pdf
          page.pdf
        end

        def opening
          page.heading(@content.title, 18)
          page.muted { page.text(@content.subtitle, size: 9) }
          pdf.move_down 9
        end

        def body
          page.text(NOTHING_CHOSEN, size: size, leading: 2) if @content.sections.empty?
          @content.sections.each { |section| section_block(section) }
          scoring_box if @content.scoring
        end

        def keep(height)
          pdf.bounds.move_past_bottom if pdf.cursor < height
        end

        def column_left
          pdf.bounds.left_side - pdf.bounds.absolute_left
        end

        def section_block(section)
          keep(KEEP_WITH_HEADING)
          page.heading(section.label, size + 2.5)
          pdf.stroke_color Page::LINE
          pdf.line_width 0.75
          pdf.stroke_horizontal_line column_left, column_left + pdf.bounds.width, at: pdf.cursor - 1
          pdf.move_down 6
          section.steps.each { |step| step_block(step) }
          pdf.move_down 2
        end

        def step_block(step)
          keep(size * 3.5)
          title = [ { text: step.label, styles: [ :bold ] } ]
          title << { text: "  ·  #{step.points} points", color: Page::MUTED } if step.points.positive?
          page.formatted(title, size: size)
          step.lines.each { |line| page.text(line, size: size, leading: 1) }
          cue_line(step.cue_words) if step.cue_words.any?
          pdf.move_down 5
        end

        def cue_line(words)
          page.formatted([ { text: "Cue words: ", color: Page::MUTED }, { text: words.join("  ·  "), styles: [ :bold ] } ], size: size)
        end

        def scoring_box
          width = pdf.bounds.width - (BOX_PADDING * 2)
          height = box_height(width)
          keep(height + 4)
          pdf.move_down 2
          top = pdf.cursor
          pdf.stroke_color Page::ACCENT
          pdf.line_width 1.2
          pdf.stroke_rounded_rectangle [ column_left, top ], pdf.bounds.width, height, 8

          pdf.indent(BOX_PADDING, BOX_PADDING) do
            pdf.move_down BOX_PADDING
            page.heading(@content.scoring.heading, size + 1.5)
            pdf.move_down 3
            page.text(@content.scoring.text, size: size, leading: 1)
            pdf.move_down 9
            page.text(@content.scoring.tally, size: size)
          end

          pdf.move_cursor_to top - height
        end

        def box_height(width)
          title = page.heading_height(@content.scoring.heading, size + 1.5, width: width)
          text = page.height_of(@content.scoring.text, width: width, size: size, leading: 1)
          tally = page.height_of(@content.scoring.tally, width: width, size: size)

          title + text + tally + 12 + (BOX_PADDING * 2)
        end
    end
  end
end
