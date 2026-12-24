module Analysis
  class AnalyseThrough
    def self.call(chapter)
      chapter.up_to_here.reorder(:position).each do |earlier_or_same|
        return :refused if AnalyseChapter.call(earlier_or_same).analysis_refused?

        yield earlier_or_same if block_given?
      end

      :analysed
    end
  end
end
