module Authentication
  extend ActiveSupport::Concern

  included do
    prepend_before_action :require_sign_in
    prepend_before_action :set_current_grown_up
    helper_method :signed_in?
  end

  class_methods do
    def allow_signed_out_access(**options)
      skip_before_action :require_sign_in, **options
    end
  end

  private

    def set_current_grown_up
      grown_up = GrownUp.find_by(id: session[:grown_up_id])
      Current.grown_up = grown_up if grown_up&.allowed?
    end

    def require_sign_in
      return if signed_in?

      if request.get? || request.head?
        flash.keep
      else
        flash[:notice] = "You were signed out. Sign in again to carry on."
      end
      redirect_to sign_in_path
    end

    def signed_in?
      Current.grown_up.present?
    end

    def start_session_for(grown_up)
      reset_session
      session[:grown_up_id] = grown_up.id
    end
end
