module PackScoped
  extend ActiveSupport::Concern

  included do
    before_action :set_reading_group
    before_action :set_chapter
  end

  private

    def set_reading_group
      @reading_group = Current.grown_up.reading_groups.eager_load(:grown_up_book, book: :chapters).find_by(id: params[:reading_group_id])
      group_gone unless @reading_group
    end

    def set_chapter
      @chapter = @reading_group.book.chapters.find { |chapter| chapter.id.to_s == params[:chapter_id] }
      redirect_to @reading_group, notice: "That chapter isn't in this book.", status: :see_other unless @chapter
    end

    def find_pack
      pack = ChapterPack.includes(:pack_sections, pictures: { image_attachment: :blob }).find_by(chapter: @chapter, age_range: @reading_group.age_range)
      pack.chapter = @chapter if pack
      pack
    end

    def set_ready_pack
      @pack = find_pack
      return if @pack&.state_for(@reading_group.sections) == :ready

      redirect_to @reading_group, notice: "That pack isn't ready yet. Make it from the chapter list.", status: :see_other
    end
end
