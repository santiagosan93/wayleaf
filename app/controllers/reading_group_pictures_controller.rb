class ReadingGroupPicturesController < ApplicationController
  before_action :set_reading_group
  before_action :set_picture

  def update
    case on ? @reading_group.leave_out!(@picture) : @reading_group.put_back!(@picture)
    when :saved
      head :no_content
    when :removed
      group_gone
    end
  end

  private

    def set_reading_group
      @reading_group = Current.grown_up.reading_groups.eager_load(:grown_up_book).find_by(id: params[:reading_group_id])
      group_gone unless @reading_group
    end

    def set_picture
      @picture = @reading_group.pack_pictures.find_by(id: params[:id])
      redirect_to @reading_group, notice: "That picture isn't in this pack any more.", status: :see_other unless @picture
    end

    def on
      ActiveModel::Type::Boolean.new.cast(params.expect(:on))
    end
end
