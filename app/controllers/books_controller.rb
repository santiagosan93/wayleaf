class BooksController < ApplicationController
  MAX_UPLOAD_BYTES = 50.megabytes
  SEARCH_LIMIT = 24

  def new
    @query = params[:q].to_s.squish
    @held_book_ids = Current.grown_up.book_ids
    if @query.present?
      @results = Book.catalog.approved.search(@query).with_attached_cover.order(:title).limit(SEARCH_LIMIT)
    else
      @classics = Book.classics
    end
  end

  def create
    file = params[:epub]
    return redirect_to(new_book_path, alert: "Choose an EPUB file to upload.") unless file.respond_to?(:path)
    return redirect_to(new_book_path, alert: "That file is larger than 50 MB.") if file.size > MAX_UPLOAD_BYTES

    grown_up_book = Books::Add.call(grown_up: Current.grown_up, file: file)
    book = grown_up_book.book
    if book.chapters_approved?
      redirect_to root_path, notice: "#{book.title} is in your library."
    else
      redirect_to book_chapters_path(book)
    end
  rescue Epub::Error => error
    redirect_to new_book_path, alert: error.message
  end
end
