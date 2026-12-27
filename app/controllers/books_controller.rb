class BooksController < ApplicationController
  SEARCH_LIMIT = 24

  def new
    @query = params[:q].to_s.squish
    @owner = Current.grown_up.owner?
    @public_ticked = flash[:public_ticked]
    @held_book_ids = Current.grown_up.book_ids
    if @query.present?
      @results = Book.catalog.approved.search(@query).with_attached_cover.order(:title).limit(SEARCH_LIMIT)
    else
      @classics = Book.classics
    end
  end

  def create
    book = Books::Add.call(grown_up: Current.grown_up, file: params[:book_file], token: params[:creation_token], public: public_param).book
    if book.chapters_approved?
      redirect_to root_path, notice: "#{book.title} is in your library."
    else
      redirect_to book_chapters_path(book)
    end
  rescue Books::Error => error
    redirect_to new_book_path, alert: error.message, flash: { public_ticked: public_param }
  end

  private

    def page_open_too_long
      flash[:public_ticked] = public_param
      super
    end

    def public_param
      Current.grown_up.owner? && params[:public] == "1"
    end
end
