class PacksController < ApplicationController
  before_action :set_reading_group
  before_action :set_chapter

  def create
    case Packs::Request.call(@reading_group, @chapter)
    when :unavailable
      redirect_to @reading_group, alert: "#{@chapter.title} can't be made.", status: :see_other
    when :removed
      group_gone
    else
      redirect_to @reading_group, status: :see_other
    end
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
end
