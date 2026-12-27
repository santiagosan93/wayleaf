module OmniauthHelpers
  def mock_google_sign_in(name: "Alex Rivera", email: "alex@example.com")
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: "google_oauth2",
      uid: "test-uid-#{email}",
      info: { email: email, name: name }
    )
  end

  def sign_in_as(name, email)
    mock_google_sign_in(name: name, email: email)
    get "/auth/google_oauth2/callback"
  end

  def mock_failed_google_sign_in
    OmniAuth.config.mock_auth[:google_oauth2] = :invalid_credentials
    OmniAuth.config.logger = Logger.new(nil)
  end
end

RSpec.configure do |config|
  config.include OmniauthHelpers, type: :request

  config.before(:each, type: :request) do
    OmniAuth.config.test_mode = true
    mock_google_sign_in
  end

  config.after(:each, type: :request) do
    OmniAuth.config.test_mode = false
    OmniAuth.config.mock_auth[:google_oauth2] = nil
    OmniAuth.config.logger = Rails.logger
  end
end
