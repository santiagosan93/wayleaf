class LibraryController < ApplicationController
  allow_signed_out_access only: :show

  def show
    return render "landing/show" if landing_page?

    @grown_up_books = Current.grown_up.grown_up_books.eager_load(book: { cover_attachment: :blob }).order(created_at: :desc)
  end

  private

    def landing_page?
      !signed_in?
    end
end
