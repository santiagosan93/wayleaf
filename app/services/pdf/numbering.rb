module Pdf
  module Numbering
    UNITS = Heading::UNITS.split("|").freeze
    TEENS = %w[ ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen ].freeze
    TENS = %w[ twenty thirty forty fifty sixty seventy eighty ninety ].freeze
    WORDS = [ *UNITS, *TEENS, *TENS.product([ "", *UNITS ]).map(&:join) ].freeze
    ROMAN_TENS = [ "", "x", "xx", "xxx", "xl", "l", "lx", "lxx", "lxxx", "xc", "c", "cx", "cxx", "cxxx", "cxl" ].freeze
    ROMAN_UNITS = [ "", "i", "ii", "iii", "iv", "v", "vi", "vii", "viii", "ix" ].freeze
    ROMANS = ROMAN_TENS.product(ROMAN_UNITS).map(&:join).drop(1).freeze
    VALUES = [ WORDS, ROMANS ].flat_map { |names| names.each.with_index(1).to_a }.to_h.freeze

    def self.value(title)
      number = Heading.number(title)&.delete_prefix("chapter")
      number&.match?(/\A\d+\z/) ? number.to_i : VALUES[number]
    end

    def self.in_order(starts)
      last = 0
      new_part = false

      starts.select do |start|
        new_part ||= Heading::DIVIDER.match?(start.title)
        value = value(start.title)
        next unless value == last + 1 || (new_part && value == 1)

        new_part = false
        last = value
      end
    end
  end
end
