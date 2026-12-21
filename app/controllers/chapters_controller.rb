class ChaptersController < ApplicationController
  before_action :set_book
  before_action :require_unapproved_book

  def index
    @chapters = @book.chapters
  end

  def destroy
    @book.chapters.find(params[:id]).remove_and_renumber!
    redirect_to book_chapters_path(@book)
  end

  private

    def set_book
      @book = Current.grown_up.books.find(params[:book_id])
    end

    def require_unapproved_book
      redirect_to root_path if @book.chapters_approved?
    end
end
