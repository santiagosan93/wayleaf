require "rails_helper"

RSpec.describe "Signing in" do
  it "sends a signed-out visitor to the sign-in page" do
    visit root_path

    expect(page).to have_current_path(sign_in_path)
    expect(page).to have_button("Sign in with Google")
  end

  it "shows the empty library with the grown-up's name after signing in" do
    visit root_path
    click_button "Sign in with Google"

    expect(page).to have_current_path(root_path)
    expect(page).to have_text("Your library")
    expect(page).to have_text("Your library is empty")
    expect(page).to have_text("Alex Rivera")
    expect(page).to have_link("+ Add a book", href: new_book_path)
  end

  it "returns to the sign-in page after signing out" do
    visit root_path
    click_button "Sign in with Google"
    click_button "Sign out"

    expect(page).to have_current_path(sign_in_path)
    visit root_path
    expect(page).to have_current_path(sign_in_path)
  end

  it "goes back to the sign-in page with a message when Google sign-in fails" do
    mock_failed_google_sign_in

    visit root_path
    click_button "Sign in with Google"

    expect(page).to have_current_path(sign_in_path)
    expect(page).to have_text("Google sign-in didn't work")
  end
end
