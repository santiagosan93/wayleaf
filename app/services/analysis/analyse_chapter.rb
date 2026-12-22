module Analysis
  class AnalyseChapter
    def self.call(chapter)
      new(chapter).call
    end

    def initialize(chapter)
      @chapter = chapter
    end

    def call
      @chapter.with_lock do
        next @chapter if @chapter.analysed?

        analysis = request_analysis
        record(analysis)
        @chapter
      end
    end

    private

      def request_analysis
        reply = Ai::Client.new(:chapter_analysis).text(prompt: Prompt.new(@chapter).to_s, schema: Schema::CHAPTER)
        raise Ai::Refused, "chapter #{@chapter.position} analysis was refused" if reply.refused?

        reply.content
      end

      def record(analysis)
        book = @chapter.book

        analysis.fetch("new_subjects").each do |entry|
          subject = book.subjects.find_or_create_by!(key: entry["key"]) do |created|
            created.kind = entry["kind"]
            created.name = entry["name"]
            created.first_chapter = @chapter
          end

          subject.looks.find_or_create_by!(from_chapter: @chapter) { |look| look.design_card = entry["design_card"] }
        end

        analysis.fetch("look_changes").each do |entry|
          subject = book.subjects.find_by(key: entry["key"])
          subject&.looks&.find_or_create_by!(from_chapter: @chapter) { |look| look.design_card = entry["design_card"] }
        end

        @chapter.update!(analysis: analysis, analyzed_at: Time.current)
      end
  end
end
