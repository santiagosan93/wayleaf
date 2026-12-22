class ReadingGroupSectionsController < ApplicationController
  before_action :set_reading_group

  def update
    case @reading_group.set_section!(params[:id], on)
    when :saved
      head :no_content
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
