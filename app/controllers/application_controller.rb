class ApplicationController < ActionController::Base
  include Authentication

  allow_browser versions: :modern

  stale_when_importmap_changes

  private

    def book_gone
      redirect_to root_path, notice: "That book is already out of your library.", status: :see_other
    end

    def group_gone
      redirect_to root_path, notice: "That reading group has been removed.", status: :see_other
    end
end
