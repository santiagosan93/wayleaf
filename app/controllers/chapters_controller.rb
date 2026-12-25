class ChaptersController < ApplicationController
  before_action :set_book
  before_action :require_unapproved_book

  def index
    @chapters = @book.chapters
    @removing = FrontOrBackMatter.among(@chapters, author: @book.author).map { |chapter| chapter.id.to_s }
  end

  private

    def set_book
      @book = Current.grown_up.books.find_by(id: params[:book_id])
      book_gone unless @book
    end

    def require_unapproved_book
      redirect_to root_path if @book.chapters_approved?
    end
end
