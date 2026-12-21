class ChapterApprovalsController < ApplicationController
  def create
    book = Current.grown_up.books.find(params[:book_id])
    if book.chapters.none?
      redirect_to book_chapters_path(book), alert: "Keep at least one chapter before approving."
    else
      book.approve_chapters! unless book.chapters_approved?
      redirect_to root_path, notice: "#{book.title} is in your library."
    end
  end
end
