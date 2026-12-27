class ReadingGroupChapterListsController < ApplicationController
  before_action :set_reading_group

  def show
    render partial: "reading_groups/chapter_list", locals: { list: Packs::ChapterList.new(@reading_group) }
  end

  private

    def set_reading_group
      @reading_group = Current.grown_up.reading_groups.eager_load(:grown_up_book, :book).find_by(id: params[:reading_group_id])
      group_gone unless @reading_group
    end
end
