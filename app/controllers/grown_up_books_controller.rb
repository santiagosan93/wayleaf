class GrownUpBooksController < ApplicationController
  def show
    @grown_up_book = Current.grown_up.grown_up_books.find(params[:id])
    redirect_to book_chapters_path(@grown_up_book.book) unless @grown_up_book.book.chapters_approved?
  end

  def create
    book = Book.catalog.approved.find(params[:book_id])
    Current.grown_up.shelve!(book)
    redirect_to root_path, notice: "#{book.title} is in your library."
  end

  def destroy
    grown_up_book = Current.grown_up.grown_up_books.find(params[:id])
    title = grown_up_book.book.title
    grown_up_book.remove!
    redirect_to root_path, notice: "#{title} is out of your library.", status: :see_other
  end
end
