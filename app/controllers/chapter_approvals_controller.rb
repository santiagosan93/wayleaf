class ChapterApprovalsController < ApplicationController
  def create
    @book = Current.grown_up.books.find(params[:book_id])
    case @book.approve_chapters!(removing: removed_chapter_ids)
    when :approved
      redirect_to root_path, notice: library_notice
    when :already_approved
      if approved_list_matches_request?
        redirect_to root_path, notice: library_notice
      else
        redirect_to root_path, alert: "Another grown-up with this book approved its chapter list first, so your changes weren't applied. #{@book.title} is in your library with the chapter list they approved."
      end
    else
      @chapters = @book.chapters
      @removing = removed_chapter_ids.map(&:to_s)
      flash.now[:alert] = "Keep at least one chapter before approving."
      render "chapters/index", status: :unprocessable_entity
    end
  end

  private

    def library_notice
      "#{@book.title} is in your library."
    end

    def approved_list_matches_request?
      return false if shown_chapter_ids.empty?

      wanted = shown_chapter_ids - removed_chapter_ids.map(&:to_s)
      wanted.to_set == @book.chapters.pluck(:id).map(&:to_s).to_set
    end

    def removed_chapter_ids
      params.permit(remove_chapter_ids: [])[:remove_chapter_ids] || []
    end

    def shown_chapter_ids
      (params.permit(shown_chapter_ids: [])[:shown_chapter_ids] || []).map(&:to_s)
    end
end
