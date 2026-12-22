class GrownUpBooksController < ApplicationController
  def show
    @grown_up_book = Current.grown_up.grown_up_books.eager_load(:book).find_by(id: params[:id])
    if @grown_up_book.nil?
      book_gone
    elsif !@grown_up_book.book.chapters_approved?
      redirect_to book_chapters_path(@grown_up_book.book)
    end
  end

  def create
    book = Book.catalog.approved.find_by(id: params[:book_id])
    if book
      Current.grown_up.shelve!(book)
      redirect_to root_path, notice: "#{book.title} is in your library."
    else
      redirect_to new_book_path, alert: "That book isn't in Wayleaf's catalog."
    end
  end

  def destroy
    grown_up_book = Current.grown_up.grown_up_books.eager_load(:book).find_by(id: params[:id])
    case grown_up_book ? grown_up_book.remove! : :already_removed
    when :removed
      redirect_to root_path, notice: "#{grown_up_book.book.title} is out of your library.", status: :see_other
    when :already_removed
      book_gone
    end
  end
end
