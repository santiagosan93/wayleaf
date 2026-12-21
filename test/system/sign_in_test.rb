require "application_system_test_case"

class SignInTest < ApplicationSystemTestCase
  setup do
    OmniAuth.config.test_mode = true
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: "google_oauth2",
      uid: "test-uid",
      info: { email: "alex@example.com", name: "Alex Rivera" }
    )
  end

  teardown do
    OmniAuth.config.test_mode = false
    OmniAuth.config.mock_auth[:google_oauth2] = nil
  end

  test "a signed-out visitor is sent to the sign-in page" do
    visit root_path

    assert_current_path sign_in_path
    assert_button "Sign in with Google"
  end

  test "signing in shows the empty library with the grown-up's name" do
    visit root_path
    click_button "Sign in with Google"

    assert_current_path root_path
    assert_text "Your library"
    assert_text "Your library is empty"
    assert_text "Alex Rivera"
    assert_button "+ Add a book", disabled: true
  end

  test "signing out returns to the sign-in page" do
    visit root_path
    click_button "Sign in with Google"
    click_button "Sign out"

    assert_current_path sign_in_path
    visit root_path
    assert_current_path sign_in_path
  end

  test "a failed Google sign-in goes back to the sign-in page with a message" do
    OmniAuth.config.mock_auth[:google_oauth2] = :invalid_credentials
    OmniAuth.config.logger = Logger.new(nil)

    visit root_path
    click_button "Sign in with Google"

    assert_current_path sign_in_path
    assert_text "Google sign-in didn't work"
  end
end
