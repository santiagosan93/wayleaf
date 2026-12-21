class GrownUpBooksController < ApplicationController
  def create
    book = Book.catalog.approved.find(params[:book_id])
    Current.grown_up.grown_up_books.find_or_create_by!(book: book)
    redirect_to root_path, notice: "#{book.title} is in your library."
  end
end
