require "test_helper"

class AuthCallbackTest < ActionDispatch::IntegrationTest
  test "callback for a provider other than Google is not found" do
    get "/auth/github/callback"

    assert_response :not_found
  end
end
