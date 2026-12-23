module Packs
  class Cast
    def initialize(chapter)
      @looks = Sheets::ForChapter.looks(chapter)
    end

    attr_reader :looks

    def empty?
      @looks.empty?
    end

    def keys
      subjects.map(&:key)
    end

    def subjects
      @looks.map(&:subject)
    end

    def look_for(key)
      @looks.find { |look| look.subject.key == key }
    end

    def name_for(key)
      look_for(key).subject.name
    end

    def kind_of(key)
      look_for(key).subject.kind
    end
  end
end
