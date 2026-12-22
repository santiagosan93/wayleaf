class ActivitySection
  Entry = Data.define(:key, :label, :teaser)

  ALL = [
    Entry.new(key: "before_reading", label: "Before reading", teaser: "Guess the story from a picture and meet who's new"),
    Entry.new(key: "during_reading", label: "During reading", teaser: "Listen-for cues, sound effects and points"),
    Entry.new(key: "after_reading", label: "After reading", teaser: "What happens next, and scene cards to put in order"),
    Entry.new(key: "thinking_and_talking", label: "Thinking and talking", teaser: "Would you rather, what would you do"),
    Entry.new(key: "making", label: "Making", teaser: "Draw, cut out and act it out"),
    Entry.new(key: "play", label: "Play", teaser: "Scavenger hunts and charades")
  ].freeze

  def self.keys
    ALL.map(&:key)
  end
end
