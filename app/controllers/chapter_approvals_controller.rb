class ChapterApprovalsController < ApplicationController
  def create
    book = Current.grown_up.books.find(params[:book_id])
    if book.chapters_approved? || book.approve_chapters!(removing: removed_chapter_ids)
      redirect_to root_path, notice: "#{book.title} is in your library."
    else
      redirect_to book_chapters_path(book), alert: "Keep at least one chapter before approving."
    end
  end

  private

    def removed_chapter_ids
      params.permit(remove_chapter_ids: [])[:remove_chapter_ids] || []
    end
end
