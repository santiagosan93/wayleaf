class SettingsController < ApplicationController
  def show
    @grown_up = Current.grown_up
  end

  def update
    @grown_up = Current.grown_up

    case @grown_up.choose_paper_size(settings_params[:paper_size], opened: params.dig(:opened, :paper_size))
    when :saved
      redirect_to settings_path, notice: "Saved.", status: :see_other
    when :invalid
      flash.now[:alert] = "Choose A4 or US Letter."
      @grown_up.restore_attributes
      render :show, status: :unprocessable_entity
    end
  end

  private

    def settings_params
      params.expect(grown_up: [ :paper_size ])
    end
end
