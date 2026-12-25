require "rails_helper"

RSpec.describe "Signing in when only some emails are allowed" do
  around do |example|
    before = Rails.configuration.x.allowed_emails
    example.run
  ensure
    Rails.configuration.x.allowed_emails = before
  end

  def allow(*emails)
    Rails.configuration.x.allowed_emails = emails
  end

  def sign_in
    get "/auth/google_oauth2/callback"
  end

  let(:email) { OmniAuth.config.mock_auth[:google_oauth2].info.email }

  it "lets in an email on the list, whatever its capitals" do
    allow(email.downcase)
    OmniAuth.config.mock_auth[:google_oauth2].info.email = email.upcase
    sign_in

    expect(response).to redirect_to(root_path)
    expect(GrownUp.count).to eq(1)
  end

  it "turns away an email that is not on the list, and saves nothing" do
    allow("someone-else@example.com")
    sign_in

    expect(response).to redirect_to(sign_in_path)
    expect(flash[:alert]).to eq("Wayleaf is invite-only for now, and that Google account isn't on the list.")
    expect(GrownUp.count).to eq(0)

    get new_book_path
    expect(response).to redirect_to(sign_in_path)
  end

  it "turns everyone away when the list is empty" do
    allow
    sign_in

    expect(response).to redirect_to(sign_in_path)
  end

  it "signs out someone who is taken off the list" do
    allow(email)
    sign_in
    allow("someone-else@example.com")
    get new_book_path

    expect(response).to redirect_to(sign_in_path)
  end
end
