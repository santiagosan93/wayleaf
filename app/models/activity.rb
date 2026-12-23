class Activity
  EVERY_AGE = %w[ 4_5 6_7 8_10 11_13 ].freeze

  Entry = Data.define(:key, :label, :section, :types, :age_ranges, :cues, :needs_earlier_chapter) do
    def initialize(key:, label:, section:, types:, age_ranges:, cues: false, needs_earlier_chapter: false)
      super
    end

    def suits?(age_range)
      age_ranges.include?(age_range)
    end
  end

  ALL = [
    Entry.new(key: "picture_walk", label: "Picture walk", section: "before_reading", types: %w[ O ], age_ranges: %w[ 4_5 6_7 8_10 ]),
    Entry.new(key: "last_time_on", label: "Last time on…", section: "before_reading", types: %w[ R ], age_ranges: EVERY_AGE, needs_earlier_chapter: true),
    Entry.new(key: "meet_the_new_character", label: "Meet the new character", section: "before_reading", types: %w[ W ], age_ranges: %w[ 4_5 6_7 8_10 ]),
    Entry.new(key: "word_to_listen_for", label: "Word to listen for", section: "before_reading", types: %w[ vocab ], age_ranges: %w[ 6_7 8_10 11_13 ], cues: true),

    Entry.new(key: "listen_for_cues", label: "Listen-for cues", section: "during_reading", types: %w[ TPR ], age_ranges: EVERY_AGE, cues: true),
    Entry.new(key: "sound_effects", label: "Sound effects on cue words", section: "during_reading", types: %w[ TPR ], age_ranges: %w[ 4_5 6_7 8_10 ], cues: true),
    Entry.new(key: "action_moves", label: "Action moves", section: "during_reading", types: %w[ TPR ], age_ranges: %w[ 4_5 6_7 ], cues: true),
    Entry.new(key: "hold_up_the_scene_card", label: "Hold up the matching scene card", section: "during_reading", types: %w[ R ], age_ranges: %w[ 4_5 6_7 ]),
    Entry.new(key: "listening_bingo", label: "Listening bingo", section: "during_reading", types: %w[ trigger ], age_ranges: %w[ 4_5 6_7 8_10 ], cues: true),
    Entry.new(key: "counting_a_word", label: "Counting a word", section: "during_reading", types: %w[ trigger ], age_ranges: %w[ 6_7 8_10 11_13 ], cues: true),
    Entry.new(key: "finish_the_line", label: "Finish the line", section: "during_reading", types: %w[ C ], age_ranges: %w[ 4_5 6_7 ]),
    Entry.new(key: "pause_and_predict", label: "Pause and predict", section: "during_reading", types: %w[ O DR-TA ], age_ranges: EVERY_AGE),

    Entry.new(key: "what_happens_next", label: "What happens next?", section: "after_reading", types: %w[ O DR-TA ], age_ranges: EVERY_AGE),
    Entry.new(key: "scene_cards_in_order", label: "Put the scene cards in order", section: "after_reading", types: %w[ R ], age_ranges: %w[ 4_5 6_7 ]),
    Entry.new(key: "whose_is_this", label: "Whose is this?", section: "after_reading", types: %w[ W ], age_ranges: %w[ 4_5 6_7 ]),
    Entry.new(key: "who_said_it", label: "Who said it?", section: "after_reading", types: %w[ R ], age_ranges: %w[ 8_10 11_13 ]),
    Entry.new(key: "word_of_the_chapter", label: "Word of the chapter", section: "after_reading", types: %w[ vocab ], age_ranges: %w[ 6_7 8_10 11_13 ], cues: true),

    Entry.new(key: "what_would_you_do", label: "What would you do?", section: "thinking_and_talking", types: %w[ D ], age_ranges: EVERY_AGE),
    Entry.new(key: "would_you_rather", label: "Would you rather", section: "thinking_and_talking", types: %w[ D ], age_ranges: EVERY_AGE),
    Entry.new(key: "was_it_fair", label: "Was it fair?", section: "thinking_and_talking", types: %w[ O ], age_ranges: %w[ 8_10 11_13 ]),
    Entry.new(key: "another_point_of_view", label: "Another point of view", section: "thinking_and_talking", types: %w[ O ], age_ranges: %w[ 8_10 11_13 ]),
    Entry.new(key: "then_and_now", label: "Then and now", section: "thinking_and_talking", types: %w[ D ], age_ranges: %w[ 8_10 11_13 ]),
    Entry.new(key: "big_questions", label: "Big questions", section: "thinking_and_talking", types: %w[ D ], age_ranges: %w[ 11_13 ]),
    Entry.new(key: "guess_now_check_next_chapter", label: "Guess now, check next chapter", section: "thinking_and_talking", types: %w[ O DR-TA ], age_ranges: %w[ 8_10 11_13 ]),

    Entry.new(key: "draw_what_happens_next", label: "Draw what happens next", section: "making", types: %w[ making ], age_ranges: %w[ 4_5 6_7 8_10 ]),
    Entry.new(key: "puppet_or_mask", label: "Puppet or mask cut-out", section: "making", types: %w[ making ], age_ranges: %w[ 4_5 6_7 ]),
    Entry.new(key: "design_your_own", label: "Design your own", section: "making", types: %w[ making ], age_ranges: %w[ 6_7 8_10 11_13 ]),
    Entry.new(key: "comic_strip", label: "Comic strip with empty speech bubbles", section: "making", types: %w[ making ], age_ranges: %w[ 8_10 11_13 ]),
    Entry.new(key: "act_it_out", label: "Act it out", section: "making", types: %w[ making ], age_ranges: EVERY_AGE),

    Entry.new(key: "home_scavenger_hunt", label: "Home scavenger hunt", section: "play", types: %w[ play ], age_ranges: %w[ 4_5 6_7 ]),
    Entry.new(key: "charades", label: "Charades", section: "play", types: %w[ play ], age_ranges: %w[ 6_7 8_10 11_13 ])
  ].freeze

  def self.keys
    ALL.map(&:key)
  end

  def self.find(key)
    ALL.find { |entry| entry.key == key }
  end

  def self.for(section:, age_range:, chapter_position:)
    ALL.select do |entry|
      entry.section == section && entry.suits?(age_range) && (!entry.needs_earlier_chapter || chapter_position > 1)
    end
  end
end
