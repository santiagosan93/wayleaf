class PictureRetriesController < ApplicationController
  before_action :set_reading_group
  before_action :set_picture

  def create
    @picture.request_retry!

    respond_to do |format|
      format.turbo_stream { render turbo_stream: card_stream }
      format.html { redirect_to reading_group_chapter_pack_path(@reading_group, @pack.chapter_id), status: :see_other }
    end
  rescue ActiveRecord::RecordNotFound
    picture_gone
  end

  private

    def set_reading_group
      @reading_group = Current.grown_up.reading_groups.eager_load(:grown_up_book).find_by(id: params[:reading_group_id])
      group_gone unless @reading_group
    end

    def set_picture
      @picture = @reading_group.pack_pictures.eager_load(chapter_pack: { chapter: :book }).find_by(id: params[:picture_id])
      return picture_gone unless @picture

      @pack = @picture.chapter_pack
    end

    def picture_gone
      redirect_to @reading_group, notice: "That picture isn't in this pack any more.", status: :see_other
    end

    def card_stream
      card = Packs::Preview.new(@reading_group, @pack).card(@picture.id)
      return turbo_stream.remove(@picture) unless card

      turbo_stream.replace(card.picture, partial: "packs/card", locals: { reading_group: @reading_group, card: card })
    end
end
