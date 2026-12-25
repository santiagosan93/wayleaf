class ApplicationController < ActionController::Base
  include Authentication

  allow_browser versions: :modern, unless: :landing_page?

  stale_when_importmap_changes

  rescue_from ActionController::InvalidAuthenticityToken, with: :page_open_too_long

  private

    def landing_page?
      false
    end

    def page_open_too_long
      message = "This page was open too long. Check your changes and save again."
      if request.format.turbo_stream?
        flash.now[:alert] = message
        render "layouts/page_open_too_long", formats: :turbo_stream, status: :unprocessable_entity
      else
        redirect_back_or_to root_path, alert: message, status: :see_other
      end
    end

    def book_gone
      redirect_to root_path, notice: "That book is already out of your library.", status: :see_other
    end

    def group_gone
      redirect_to root_path, notice: "That reading group has been removed.", status: :see_other
    end
end
