class LibraryController < ApplicationController
  def show
    @books = Current.grown_up.books.with_attached_cover.order("grown_up_books.created_at DESC")
  end
end
