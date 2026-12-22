class AgeRange
  Entry = Data.define(:key, :label, :listeners)

  ALL = [
    Entry.new(key: "4_5", label: "4 to 5", listeners: "Pre-readers, picture-book age"),
    Entry.new(key: "6_7", label: "6 to 7", listeners: "Beginning readers, first years of school"),
    Entry.new(key: "8_10", label: "8 to 10", listeners: "Independent readers, chapter books"),
    Entry.new(key: "11_13", label: "11 to 13", listeners: "Middle grade, longer novels")
  ].freeze

  def self.keys
    ALL.map(&:key)
  end

  def self.label(key)
    ALL.find { |entry| entry.key == key }&.label
  end
end
