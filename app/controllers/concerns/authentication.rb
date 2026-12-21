module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :set_current_grown_up
    before_action :require_sign_in
    helper_method :signed_in?
  end

  class_methods do
    def allow_signed_out_access(**options)
      skip_before_action :require_sign_in, **options
    end
  end

  private

    def set_current_grown_up
      Current.grown_up = GrownUp.find_by(id: session[:grown_up_id])
    end

    def require_sign_in
      redirect_to sign_in_path unless signed_in?
    end

    def signed_in?
      Current.grown_up.present?
    end

    def start_session_for(grown_up)
      reset_session
      session[:grown_up_id] = grown_up.id
    end
end
