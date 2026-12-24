class SessionsController < ApplicationController
  allow_signed_out_access only: %i[ new create failure ]

  def new
    redirect_to root_path if signed_in?
  end

  def create
    auth = request.env["omniauth.auth"]
    return not_invited unless GrownUp.allowed?(auth.info.email)

    start_session_for GrownUp.from_omniauth(auth, languages: request.env["HTTP_ACCEPT_LANGUAGE"])
    redirect_to root_path
  end

  def failure
    redirect_to sign_in_path, alert: "Google sign-in didn't work. Please try again."
  end

  def destroy
    reset_session
    redirect_to sign_in_path, notice: "You're signed out."
  end

  private

    def not_invited
      reset_session
      redirect_to sign_in_path, alert: "Wayleaf is invite-only for now, and that Google account isn't on the list."
    end
end
