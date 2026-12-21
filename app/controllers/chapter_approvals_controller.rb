class ChapterApprovalsController < ApplicationController
  def create
    @book = Current.grown_up.books.find(params[:book_id])
    if @book.approve_chapters!(removing: removed_chapter_ids)
      redirect_to root_path, notice: "#{@book.title} is in your library."
    else
      @chapters = @book.chapters
      @removing = removed_chapter_ids.map(&:to_s)
      flash.now[:alert] = "Keep at least one chapter before approving."
      render "chapters/index", status: :unprocessable_entity
    end
  end

  private

    def removed_chapter_ids
      params.permit(remove_chapter_ids: [])[:remove_chapter_ids] || []
    end
end
