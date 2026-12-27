require "json"
require "pdf-reader"

module Pdf
  class Extraction
    LIMITS = {
      pages: 1_000,
      lines: 200_000,
      bookmarks: 2_000,
      bookmark_depth: 6,
      stream_bytes: 10 * 1024 * 1024,
      document_decoded_bytes: 30 * 1024 * 1024,
      page_content_bytes: 5 * 1024 * 1024,
      page_shown_bytes: 100_000,
      page_form_draws: 200,
      form_depth: 16
    }.freeze

    RAISED_LENGTH = 4
    WORD_GAP = 0.15
    WIDEST_LETTER_SPACING = 0.5
    LETTER = /\A[[:alpha:]]/
    CAPITAL = /\A[^[:alnum:]]*[[:upper:]][[:space:]]*\z/
    CAPITAL_HEIGHT = 0.7
    SMALLEST_DROP = 1.5
    Piece = Struct.new(:text, :x, :y, :endx, :size, :word_gap)

    class Refused < StandardError; end

    module DecodingAllowance
      def self.open(bytes)
        @left = bytes
        PDF::Reader::Stream.prepend(self)
      end

      def self.spend(bytes)
        @left -= bytes
        raise Refused, "too_complex" if @left.negative?
      end

      def unfiltered_data
        return super if @udata

        data = super
        DecodingAllowance.spend(data.bytesize)
        data
      end
    end

    class Receiver < PDF::Reader::PageTextReceiver
      def initialize(limits)
        super()
        @limits = limits
        @shown_bytes = 0
        @form_draws = 0
        @form_depth = 0
      end

      def invoke_xobject(label)
        @state.invoke_xobject(label) do |xobject|
          draw_form(xobject) if xobject.is_a?(PDF::Reader::FormXObject)
        end
      end

      private

        def draw_form(form)
          @form_draws += 1
          @form_depth += 1
          raise Refused, "too_complex" if @form_draws > @limits[:page_form_draws] || @form_depth > @limits[:form_depth]

          form.walk(self)
          @form_depth -= 1
        end

        def internal_show_text(string)
          @shown_bytes += string.to_s.bytesize
          raise Refused, "too_complex" if @shown_bytes > @limits[:page_shown_bytes]

          super
        end
    end

    def self.run(path, limits)
      RubyVM::YJIT.enable if defined?(RubyVM::YJIT.enable)
      result = new(path, JSON.parse(limits, symbolize_names: true)).call
      $stdout.write(JSON.generate(result))
    rescue Refused => refusal
      $stdout.write(JSON.generate(refused: refusal.message))
    rescue PDF::Reader::EncryptedPDFError
      $stdout.write(JSON.generate(refused: "locked"))
    rescue StandardError, SystemStackError, NoMemoryError => error
      $stdout.write(JSON.generate(refused: "damaged", detail: "#{error.class}: #{error.message}".scrub[0, 500]))
    end

    def initialize(path, limits)
      @path = path
      @limits = limits
      @text_chars = 0
      @line_count = 0
    end

    def call
      DecodingAllowance.open(@limits[:document_decoded_bytes])
      @reader = PDF::Reader.new(@path, max_stream_bytes: @limits[:stream_bytes])
      raise Refused, "too_many_pages" if @reader.page_count > @limits[:pages]

      pages = @reader.pages.map { |page| lines_on(page) }
      { title: info_value(:Title), author: info_value(:Author), pages: pages, bookmarks: bookmarks }
    end

    private

      def lines_on(page)
        check_content_size(page)
        receiver = Receiver.new(@limits)
        page.walk(receiver)
        glyphs = receiver.runs(merge: false, skip_overlapping: false)
        lines = rows(seat_dropped_capitals(pieces(glyphs))).map { |row| line(row) }.reject { |text, *| text.empty? }

        @line_count += lines.size
        @text_chars += lines.sum { |text, *| text.length }
        raise Refused, "too_much_text" if @line_count > @limits[:lines] || @text_chars > @limits[:text_chars]

        lines
      end

      def check_content_size(page)
        parts = [ page.objects.deref_stream_or_array(page.page_object[:Contents]) ].flatten.compact
        bytes = 0

        parts.each do |part|
          bytes += page.objects.deref_stream(part)&.unfiltered_data.to_s.bytesize
          raise Refused, "too_complex" if bytes > @limits[:page_content_bytes]
        end
      end

      def pieces(glyphs)
        baselines = glyphs.group_by { |glyph| [ glyph.y.to_f.round(1), glyph.font_size ] }

        baselines.values.flat_map do |baseline|
          struck = struck_once(baseline.sort_by(&:x))
          word_gap = struck.first.font_size * WORD_GAP
          words = split(struck, word_gap)

          if words.size > 1
            word_gap += letter_spacing(struck)
            words = split(struck, word_gap)
          end

          words.map { |word| piece(word, word_gap) }
        end
      end

      def split(glyphs, word_gap)
        glyphs.slice_when { |left, right| right.x - left.endx > word_gap }.to_a
      end

      def letter_spacing(glyphs)
        gaps = glyphs.each_cons(2).filter_map { |left, right| right.x - left.endx if LETTER.match?(left.text) && LETTER.match?(right.text) }
        spacings = gaps.select { |gap| gap < glyphs.first.font_size * WIDEST_LETTER_SPACING }
        spacings.empty? ? 0 : spacings.sort[(spacings.size - 1) / 2].clamp(0..)
      end

      def struck_once(glyphs)
        previous = nil

        glyphs.reject do |glyph|
          double = previous && glyph.text == previous.text && glyph.x - previous.x < glyph.font_size * 0.15
          previous = glyph unless double
          double
        end
      end

      def piece(glyphs, word_gap)
        first = glyphs.first
        Piece.new(glyphs.map(&:text).join, first.x, first.y, glyphs.last.endx, first.font_size, word_gap)
      end

      def seat_dropped_capitals(pieces)
        smallest = pieces.map(&:size).min
        capitals = pieces.select { |piece| piece.size > smallest * SMALLEST_DROP && CAPITAL.match?(piece.text) }
        pieces - capitals.select { |capital| seat(capital, pieces) }
      end

      def seat(capital, pieces)
        beside = pieces.select { |piece| beside?(capital, piece) }
        opening, *wrapped = beside.sort_by { |piece| [ -piece.y, piece.x ] }.uniq(&:y)
        return unless opening && opening.y - capital.y >= opening.size

        new_word = opening.x - (wrapped.map(&:x).min || capital.endx) > opening.word_gap
        opening.text = [ capital.text, opening.text ].join(new_word ? " " : "")
        [ opening, *wrapped ].each { |piece| piece.x = capital.x }
      end

      def beside?(capital, piece)
        rise = piece.y - capital.y
        highest = (capital.size - piece.size) * CAPITAL_HEIGHT + piece.size * 0.5
        rise.between?(piece.size * -0.5, highest) && piece.x > capital.x && piece.x - capital.endx <= piece.size
      end

      def rows(pieces)
        pieces.sort_by { |piece| [ -piece.y, piece.x ] }.each_with_object([]) do |piece, rows|
          if rows.any? && same_row?(rows.last.first, piece)
            rows.last << piece
          else
            rows << [ piece ]
          end
        end
      end

      def same_row?(first, piece)
        smaller, larger = [ first, piece ].sort_by(&:size)
        reach = smaller.text.strip.length <= RAISED_LENGTH ? larger.size * 0.5 : smaller.size * 0.4
        (first.y - piece.y).abs <= reach
      end

      def line(row)
        ordered = row.sort_by(&:x)
        text = +""
        previous = nil

        ordered.each do |piece|
          text << " " if previous && piece.x - previous.endx > piece.word_gap
          text << piece.text.to_s.encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
          previous = piece
        end

        widest = ordered.max_by { |piece| piece.text.length }
        [ clean(text), ordered.first.x.round(1), ordered.first.y.round(1), ordered.last.endx.round(1), widest.size.to_f.round(1) ]
      end

      def clean(text)
        text.scrub.delete("\u{FFFD}").gsub(/[\u{FB00}-\u{FB06}]/) { |ligature| ligature.unicode_normalize(:nfkc) }.gsub(/[[:space:]\u0000-\u001F]+/, " ").strip
      end

      def info_value(key)
        value = @reader.info[key]
        clean(value.to_s.dup.force_encoding(Encoding::UTF_8))[0, 1_000] if value.is_a?(String)
      rescue PDF::Reader::MalformedPDFError, ArgumentError, TypeError
        nil
      end

      def bookmarks
        @bookmark_count = 0
        bookmark_list(@reader.outlines, 0)
      rescue PDF::Reader::MalformedPDFError, ArgumentError, TypeError, NoMethodError, SystemStackError
        []
      end

      def bookmark_list(items, depth)
        return [] if depth >= @limits[:bookmark_depth]

        items.filter_map do |item|
          next if @bookmark_count >= @limits[:bookmarks]

          @bookmark_count += 1
          destination = item.destination
          page = destination&.page_number
          top = destination&.y
          [ clean(item.title.to_s)[0, 1_000], page && page - 1, top&.to_f, bookmark_list(item.children, depth + 1) ]
        end
      end
  end
end
