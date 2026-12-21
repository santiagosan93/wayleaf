Rails.application.config.middleware.use OmniAuth::Builder do
  provider :google_oauth2, ENV["GOOGLE_CLIENT_ID"], ENV["GOOGLE_CLIENT_SECRET"], scope: "email,profile"
end

OmniAuth.config.allowed_request_methods = %i[ post ]

if Rails.env.development? && ENV["WAYLEAF_FAKE_GOOGLE"] == "1"
  OmniAuth.config.test_mode = true
  OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
    provider: "google_oauth2",
    uid: "fake-google-uid",
    info: { email: "grown-up@example.com", name: "Alex Rivera" }
  )
end
