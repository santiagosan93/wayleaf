class GrownUpBooksController < ApplicationController
  def create
    book = Book.catalog.approved.find(params[:book_id])
    shelve(book)
    redirect_to root_path, notice: "#{book.title} is in your library."
  end

  private

    def shelve(book)
      Current.grown_up.grown_up_books.find_or_create_by!(book: book)
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
      Current.grown_up.grown_up_books.find_by!(book: book)
    end
end
