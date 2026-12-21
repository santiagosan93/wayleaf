module OmniauthHelpers
  def mock_google_sign_in(name: "Alex Rivera", email: "alex@example.com")
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: "google_oauth2",
      uid: "test-uid-#{email}",
      info: { email: email, name: name }
    )
  end

  def mock_failed_google_sign_in
    OmniAuth.config.mock_auth[:google_oauth2] = :invalid_credentials
    OmniAuth.config.logger = Logger.new(nil)
  end
end

RSpec.configure do |config|
  %i[system request].each do |type|
    config.include OmniauthHelpers, type: type

    config.before(:each, type: type) do
      OmniAuth.config.test_mode = true
      mock_google_sign_in
    end

    config.after(:each, type: type) do
      OmniAuth.config.test_mode = false
      OmniAuth.config.mock_auth[:google_oauth2] = nil
      OmniAuth.config.logger = Rails.logger
    end
  end
end
