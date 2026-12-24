class AgeRange
  Entry = Data.define(:key, :label, :listeners, :style)

  ALL = [
    Entry.new(
      key: "4_5", label: "4 to 5", listeners: "Pre-readers, picture-book age",
      style: "Picture-book style for children aged 4 to 5: big soft rounded shapes, thick clean outlines, " \
             "flat bright colours, very simple faces (dot eyes, small smile), gentle and never scary."
    ),
    Entry.new(
      key: "6_7", label: "6 to 7", listeners: "Beginning readers, first years of school",
      style: "Picture-book style for children aged 6 to 7: rounded shapes, clean outlines, bright colours, " \
             "simple faces, a little more background detail. Friendly and never scary."
    ),
    Entry.new(
      key: "8_10", label: "8 to 10", listeners: "Independent readers, chapter books",
      style: "Illustrated chapter-book style for readers aged 8 to 10: lively ink and watercolour, " \
             "more natural proportions and richer backgrounds, faces still simple."
    ),
    Entry.new(
      key: "11_13", label: "11 to 13", listeners: "Middle grade, longer novels",
      style: "Storybook illustration for readers aged 11 to 13: painterly, more realistic proportions and " \
             "atmospheric lighting, but faces kept simple. Characters are recognised by costume colours and props."
    )
  ].freeze

  def self.keys
    ALL.map(&:key)
  end

  def self.label(key)
    ALL.find { |entry| entry.key == key }&.label
  end

  def self.listeners(key)
    ALL.find { |entry| entry.key == key }.listeners.downcase
  end

  def self.style(key)
    ALL.find { |entry| entry.key == key }.style
  end
end
