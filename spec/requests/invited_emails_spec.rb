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

  def message_for(address)
    OmniAuth.config.mock_auth[:google_oauth2].info.email = address
    sign_in
    follow_redirect!
    response.parsed_body.at_css("[role=status]").text.strip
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
    expect(GrownUp.count).to eq(0)

    get new_book_path
    expect(response).to redirect_to(sign_in_path)
  end

  it "names the account that was turned away and says where to ask for an invite" do
    allow("someone-else@example.com")

    expect(message_for("sam@example.com")).to eq("sam@example.com isn't invited yet. Wayleaf is invite-only for now. To ask for an invite, email santiagosan.osp@gmail.com.")
  end

  it "shows markup in a turned-away address as text" do
    allow("someone-else@example.com")

    expect(message_for("<img src=x onerror=alert(1)>@example.com")).to start_with("<img src=x onerror=alert(1)>@example.com isn't invited yet.")
    expect(response.parsed_body.css("[role=status] *")).to be_empty
  end

  it "turns away a Google account that comes without an email" do
    allow("someone-else@example.com")

    expect(message_for(nil)).to start_with("That Google account isn't invited yet.")
    expect(GrownUp.count).to eq(0)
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
