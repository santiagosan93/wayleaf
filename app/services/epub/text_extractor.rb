module Epub
  class TextExtractor
    BLOCK_TAGS = %w[
      address article aside blockquote body dd details div dl dt fieldset figcaption figure footer form
      h1 h2 h3 h4 h5 h6 header hr li main nav ol p pre section table tr ul
    ].to_set.freeze
    SKIPPED_TAGS = %w[ head script style title noscript ].to_set.freeze
    BLOCK_END = Object.new.freeze

    def self.clean(raw)
      lines = raw.split("\n").map { |line| line.gsub(/ +/, " ").strip }
      lines.join("\n").gsub(/\n{3,}/, "\n\n").strip
    end

    attr_reader :text

    def initialize
      @text = +""
    end

    def add(html)
      document = Nokogiri::HTML5(html.dup.force_encoding(Encoding::UTF_8).scrub)
      offsets = { nil => @text.length }
      walk(document.root, offsets) if document.root
      offsets
    end

    private

      def walk(root, offsets)
        stack = [ root ]
        until stack.empty?
          node = stack.pop
          if node.equal?(BLOCK_END)
            @text << "\n"
          elsif node.text? || node.cdata?
            @text << node.content.gsub(/[[:space:]]+/, " ")
          elsif node.element? && !SKIPPED_TAGS.include?(node.name)
            enter(node, offsets, stack)
          end
        end
      end

      def enter(node, offsets, stack)
        anchor = node["id"].presence || (node["name"].presence if node.name == "a")
        offsets[anchor] ||= @text.length if anchor
        return @text << "\n" if node.name == "br"

        if BLOCK_TAGS.include?(node.name)
          @text << "\n"
          stack.push(BLOCK_END)
        end
        node.children.reverse_each { |child| stack.push(child) }
      end
  end
end
