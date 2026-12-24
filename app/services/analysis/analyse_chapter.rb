module Analysis
  class AnalyseChapter
    def self.call(chapter)
      new(chapter).call
    end

    def initialize(chapter)
      @chapter = chapter
    end

    def call
      @chapter.answer_once(-> { ask }, done: :analysis_finished?) do |reply|
        reply.refused? ? @chapter.update!(analysis_refused_at: Time.current) : record(reply.content)
      end
    end

    private

      def ask
        prompt = Prompt.new(@chapter)
        Ai::Client.new(:chapter_analysis).text(prompt: prompt.to_s, schema: Schema.chapter(prompt.known_keys))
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

        analysis.fetch("look_changes", []).each do |entry|
          subject = book.subjects.find_by(key: entry["key"])
          subject&.looks&.find_or_create_by!(from_chapter: @chapter) { |look| look.design_card = entry["design_card"] }
        end

        @chapter.update!(analysis: analysis, analyzed_at: Time.current)
      end
  end
end
