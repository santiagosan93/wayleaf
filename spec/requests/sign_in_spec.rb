require "rails_helper"

RSpec.describe "Signing in" do
  def sign_in
    post "/auth/google_oauth2"
    follow_redirect!
  end

  it "sends a signed-out visitor to any page but the landing page to the sign-in page" do
    get new_book_path

    expect(response).to redirect_to(sign_in_path)

    follow_redirect!

    expect(response.body).to include("Sign in with Google")
  end

  it "shows the empty library with the grown-up's name after signing in" do
    sign_in

    expect(response).to redirect_to(root_path)

    follow_redirect!

    expect(response.body).to include("Your library is empty")
    expect(response.body).to include("Alex Rivera")
    expect(response.body).to include(%(href="#{new_book_path}"))
  end

  it "returns to the sign-in page after signing out and stays signed out" do
    sign_in
    delete sign_out_path

    expect(response).to redirect_to(sign_in_path)

    get new_book_path

    expect(response).to redirect_to(sign_in_path)
  end

  it "goes back to the sign-in page with a message when Google sign-in fails" do
    mock_failed_google_sign_in

    post "/auth/google_oauth2"
    follow_redirect!
    follow_redirect!

    expect(response).to redirect_to(sign_in_path)
    expect(flash[:alert]).to eq("Google sign-in didn't work. Please try again.")
  end
end
