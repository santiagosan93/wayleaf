class Activity
  EVERY_AGE = %w[ 4_5 6_7 8_10 11_13 ].freeze
  PICTURE_NEEDS = { opening: :opening_picture, any: :scene_picture }.freeze

  Entry = Data.define(:key, :label, :section, :types, :age_ranges, :about, :cues, :needs, :pictures) do
    def initialize(key:, label:, section:, types:, age_ranges:, about:, cues: false, needs: [], pictures: nil)
      super(key:, label:, section:, types:, age_ranges:, about:, cues:, needs: needs + Array(PICTURE_NEEDS[pictures]), pictures:)
    end

    def suits?(age_range)
      age_ranges.include?(age_range)
    end
  end

  ALL = [
    Entry.new(key: "picture_walk", label: "Picture walk", section: "before_reading", types: %w[ O ], age_ranges: %w[ 4_5 6_7 8_10 ], about: "The grown-up shows one or two opening pictures from this chapter and the kids guess what is going on. Point at the opening pictures by position.", pictures: :opening),
    Entry.new(key: "last_time_on", label: "Last time on…", section: "before_reading", types: %w[ R ], age_ranges: EVERY_AGE, about: "A short recap of what happened in the earlier chapters, told as three quick moments the kids can say back. Use only earlier chapters.", needs: %i[ earlier_chapter ]),
    Entry.new(key: "meet_the_new_character", label: "Meet the new character", section: "before_reading", types: %w[ W ], age_ranges: %w[ 4_5 6_7 8_10 ], about: "A character card for one character who first appears in this chapter, with a question about them that has no wrong answer.", needs: %i[ new_character ]),
    Entry.new(key: "word_to_listen_for", label: "Word to listen for", section: "before_reading", types: %w[ vocab ], age_ranges: %w[ 6_7 8_10 11_13 ], about: "One unusual word from this chapter's text. Kids listen for it and do something when they hear it.", cues: true),

    Entry.new(key: "listen_for_cues", label: "Listen-for cues", section: "during_reading", types: %w[ TPR ], age_ranges: EVERY_AGE, about: "Cue words from the text. When the grown-up reads one, kids answer with a sound or a body action.", cues: true),
    Entry.new(key: "sound_effects", label: "Sound effects on cue words", section: "during_reading", types: %w[ TPR ], age_ranges: %w[ 4_5 6_7 8_10 ], about: "Cue words that kids answer with a sound effect, such as a growl or a creak.", cues: true),
    Entry.new(key: "action_moves", label: "Action moves", section: "during_reading", types: %w[ TPR ], age_ranges: %w[ 4_5 6_7 ], about: "Cue words that kids answer with an action, such as flapping their arms at 'fly'.", cues: true),
    Entry.new(key: "hold_up_the_scene_card", label: "Hold up the matching scene card", section: "during_reading", types: %w[ R ], age_ranges: %w[ 4_5 6_7 ], about: "Kids hold up the scene card that matches what is being read. Point at the scene pictures by position.", pictures: :any),
    Entry.new(key: "listening_bingo", label: "Listening bingo", section: "during_reading", types: %w[ trigger ], age_ranges: %w[ 4_5 6_7 8_10 ], about: "A bingo card of cue words (pictures for the youngest) that kids mark when they hear them.", cues: true),
    Entry.new(key: "counting_a_word", label: "Counting a word", section: "during_reading", types: %w[ trigger ], age_ranges: %w[ 6_7 8_10 11_13 ], about: "Kids count how many times one word from the text is read aloud.", cues: true),
    Entry.new(key: "finish_the_line", label: "Finish the line", section: "during_reading", types: %w[ C ], age_ranges: %w[ 4_5 6_7 ], about: "The grown-up leaves the end of a repeated phrase from the text open and the kids say it."),
    Entry.new(key: "pause_and_predict", label: "Pause and predict", section: "during_reading", types: %w[ O DR-TA ], age_ranges: EVERY_AGE, about: "One marked spot in the chapter where the grown-up stops and asks what will happen next, then reads on to find out."),

    Entry.new(key: "what_happens_next", label: "What happens next?", section: "after_reading", types: %w[ O DR-TA ], age_ranges: EVERY_AGE, about: "At the end of the chapter, kids say what they think happens next. Nothing is checked or written."),
    Entry.new(key: "scene_cards_in_order", label: "Put the scene cards in order", section: "after_reading", types: %w[ R ], age_ranges: %w[ 4_5 6_7 ], about: "Kids put this chapter's scene cards in the order things happened. Point at the scene pictures by position.", pictures: :any),
    Entry.new(key: "whose_is_this", label: "Whose is this?", section: "after_reading", types: %w[ W ], age_ranges: %w[ 4_5 6_7 ], about: "Kids match props from the chapter to whoever owns them."),
    Entry.new(key: "who_said_it", label: "Who said it?", section: "after_reading", types: %w[ R ], age_ranges: %w[ 8_10 11_13 ], about: "A line from the chapter and kids say which character spoke it."),
    Entry.new(key: "word_of_the_chapter", label: "Word of the chapter", section: "after_reading", types: %w[ vocab ], age_ranges: %w[ 6_7 8_10 11_13 ], about: "One interesting word from the chapter's text, said and acted out together.", cues: true),

    Entry.new(key: "what_would_you_do", label: "What would you do?", section: "thinking_and_talking", types: %w[ D ], age_ranges: EVERY_AGE, about: "An open question that links the chapter to the kids' own lives: what would you do if that happened to you?"),
    Entry.new(key: "would_you_rather", label: "Would you rather", section: "thinking_and_talking", types: %w[ D ], age_ranges: EVERY_AGE, about: "A would-you-rather choice inspired by the chapter, with no right answer."),
    Entry.new(key: "was_it_fair", label: "Was it fair?", section: "thinking_and_talking", types: %w[ O ], age_ranges: %w[ 8_10 11_13 ], about: "An open question about whether something in the chapter was fair, with no right answer."),
    Entry.new(key: "another_point_of_view", label: "Another point of view", section: "thinking_and_talking", types: %w[ O ], age_ranges: %w[ 8_10 11_13 ], about: "An open question asking how another character in the chapter saw the same moment."),
    Entry.new(key: "then_and_now", label: "Then and now", section: "thinking_and_talking", types: %w[ D ], age_ranges: %w[ 8_10 11_13 ], about: "An open question comparing something in the chapter with life today."),
    Entry.new(key: "big_questions", label: "Big questions", section: "thinking_and_talking", types: %w[ D ], age_ranges: %w[ 11_13 ], about: "One big, open question the chapter raises, to talk about together."),
    Entry.new(key: "guess_now_check_next_chapter", label: "Guess now, check next chapter", section: "thinking_and_talking", types: %w[ O DR-TA ], age_ranges: %w[ 8_10 11_13 ], about: "Kids guess out loud what happens next, to check when the next chapter is read. Never written.", needs: %i[ later_chapter ]),

    Entry.new(key: "draw_what_happens_next", label: "Draw what happens next", section: "making", types: %w[ making ], age_ranges: %w[ 4_5 6_7 8_10 ], about: "Kids draw what they think happens next on a blank frame."),
    Entry.new(key: "puppet_or_mask", label: "Puppet or mask cut-out", section: "making", types: %w[ making ], age_ranges: %w[ 4_5 6_7 ], about: "A cut-out puppet or mask of one character from this chapter."),
    Entry.new(key: "design_your_own", label: "Design your own", section: "making", types: %w[ making ], age_ranges: %w[ 6_7 8_10 11_13 ], about: "Kids design their own version of something from the chapter, such as a map or a fairy."),
    Entry.new(key: "comic_strip", label: "Comic strip with empty speech bubbles", section: "making", types: %w[ making ], age_ranges: %w[ 8_10 11_13 ], about: "A comic strip frame set with empty speech bubbles the kids fill in themselves."),
    Entry.new(key: "act_it_out", label: "Act it out", section: "making", types: %w[ making ], age_ranges: EVERY_AGE, about: "Kids act out a moment of the chapter together."),

    Entry.new(key: "home_scavenger_hunt", label: "Home scavenger hunt", section: "play", types: %w[ play ], age_ranges: %w[ 4_5 6_7 ], about: "Kids find things around the home that match things in the chapter."),
    Entry.new(key: "charades", label: "Charades", section: "play", types: %w[ play ], age_ranges: %w[ 6_7 8_10 11_13 ], about: "Kids act out characters, objects or moments from the chapter for others to guess.")
  ].freeze

  def self.keys
    ALL.map(&:key)
  end

  def self.find(key)
    ALL.find { |entry| entry.key == key }
  end

  def self.for(section:, age_range:, available:)
    ALL.select do |entry|
      entry.section == section && entry.suits?(age_range) && entry.needs.all? { |need| available.fetch(need) }
    end
  end
end
