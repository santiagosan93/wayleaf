class LibraryController < ApplicationController
  def show
    @grown_up_books = Current.grown_up.grown_up_books.includes(book: { cover_attachment: :blob }).order(created_at: :desc)
  end
end
