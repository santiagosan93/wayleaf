class LeftOutPicturesController < ApplicationController
  include PackScoped

  before_action :set_ready_pack

  def update
    case @reading_group.revise_left_out!(@pack.pictures, ticked: left_out_params.fetch(:left_out, []), shown: left_out_params.fetch(:opened, []))
    when :saved
      redirect_to reading_group_chapter_pack_path(@reading_group, @chapter), notice: "Saved.", status: :see_other
    when :removed
      group_gone
    end
  end

  private

    def left_out_params
      params.permit(left_out: [], opened: [])
    end
end
