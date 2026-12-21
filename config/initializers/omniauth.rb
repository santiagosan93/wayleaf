Rails.application.config.middleware.use OmniAuth::Builder do
  provider :google_oauth2, ENV.fetch("GOOGLE_CLIENT_ID", nil), ENV.fetch("GOOGLE_CLIENT_SECRET", nil), scope: "email,profile"
end

OmniAuth.config.allowed_request_methods = %i[ post ]

if Rails.env.development? && ENV.fetch("WAYLEAF_FAKE_GOOGLE", "false") == "true"
  OmniAuth.config.test_mode = true
  OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
    provider: "google_oauth2",
    uid: "fake-google-uid",
    info: { email: "grown-up@example.com", name: "Alex Rivera" }
  )
end
