class ChapterApprovalsController < ApplicationController
  def create
    @book = Current.grown_up.books.find_by(id: params[:book_id])
    return book_gone unless @book

    removing = approval_params.fetch(:remove_chapter_ids, [])
    case @book.approve_chapters!(removing: removing, shown: approval_params.fetch(:shown_chapter_ids, []))
    when :approved, :already_approved
      redirect_to root_path, notice: "#{@book.title} is in your library."
    when :approved_by_someone_else
      redirect_to root_path, alert: "Another grown-up with this book approved its chapter list first, so your changes weren't applied. #{@book.title} is in your library with the chapter list they approved."
    when :removed
      book_gone
    when :nothing_left
      flash.now[:alert] = "Keep at least one chapter before approving."
      @chapters = @book.chapters
      @removing = removing.map(&:to_s)
      render "chapters/index", status: :unprocessable_entity
    end
  end

  private

    def approval_params
      params.permit(remove_chapter_ids: [], shown_chapter_ids: [])
    end
end
