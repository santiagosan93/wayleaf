class ReadingGroupSectionsController < ApplicationController
  before_action :set_reading_group

  def update
    case @reading_group.set_section!(params[:id], on)
    when :saved
      respond_to do |format|
        format.turbo_stream { head :no_content }
        format.html { redirect_to @reading_group, status: :see_other }
      end
    when :unknown_section
      head :unprocessable_entity
    end
  end

  private

    def set_reading_group
      @reading_group = Current.grown_up.reading_groups.find(params[:reading_group_id])
    end

    def on
      ActiveModel::Type::Boolean.new.cast(params.expect(:on))
    end
end
