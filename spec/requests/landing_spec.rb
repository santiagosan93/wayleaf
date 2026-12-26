require "rails_helper"

RSpec.describe "The landing page" do
  let(:old_iphone) { { "User-Agent" => "Mozilla/5.0 (iPhone; CPU iPhone OS 17_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.1 Mobile/15E148 Safari/604.1" } }
  let(:imessage_preview) { { "User-Agent" => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_11_1) AppleWebKit/601.2.4 (KHTML, like Gecko) Version/9.0.1 Safari/601.2.4 facebookexternalhit/1.1 Facebot Twitterbot/1.0" } }

  def sign_in
    get "/auth/google_oauth2/callback"
  end

  it "shows a signed-out visitor what Wayleaf is, with working sign-in buttons" do
    get root_path
    page = response.parsed_body

    expect(response).to have_http_status(:ok)
    expect(page.css("h1").size).to eq(1)
    expect(page.css("form[action='/auth/google_oauth2'][method=post] button").map(&:text)).to eq([ "Sign in with Google" ] * 2)
    expect(page.at_css("header a[href='#{sign_in_path}']")).to be_present
  end

  it "says where to ask for an invite, as text and as an email link" do
    get root_path
    links = response.parsed_body.css("main a[href^='mailto:']")

    expect(links.pluck("href").uniq).to eq([ "mailto:#{InvitesHelper::INVITE_EMAIL}?subject=Wayleaf%20invite" ])
    expect(links.map(&:text).uniq).to eq([ InvitesHelper::INVITE_EMAIL ])
    expect(links.size).to eq(3)
  end

  it "gives every image alt text and a size, so the page holds still while they load" do
    get root_path
    images = response.parsed_body.css("main img")

    expect(images).not_to be_empty
    expect(%w[ alt width height ].flat_map { |name| images.pluck(name) }).to all(be_present)
  end

  it "has a picture for shared links, with a full address" do
    get root_path

    expect(response.parsed_body.at_css("meta[property='og:image']")["content"]).to match(%r{\Ahttp://www\.example\.com/assets/landing/share-\h+\.jpg\z})
  end

  it "shows a signed-in grown-up the library instead" do
    sign_in
    get root_path

    expect(response.parsed_body.at_css("h1").text).to eq("Your library")
    expect(response.parsed_body.css("form[action='/auth/google_oauth2'], meta[property^='og:']")).to be_empty
  end

  it "comes back after signing out" do
    sign_in
    delete sign_out_path
    get root_path

    expect(response.parsed_body.css("form[action='/auth/google_oauth2']")).to be_present
  end

  it "opens in a browser too old for the rest of Wayleaf" do
    get root_path, headers: old_iphone

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.css("form[action='/auth/google_oauth2']")).to be_present
  end

  it "gives iMessage a picture for its link preview" do
    get root_path, headers: imessage_preview

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.at_css("meta[property='og:image']")["content"]).to end_with(".jpg")
  end

  it "still turns an old browser away from the sign-in page and the library" do
    get sign_in_path, headers: old_iphone
    expect(response).to have_http_status(:not_acceptable)

    sign_in
    get root_path, headers: old_iphone
    expect(response).to have_http_status(:not_acceptable)
  end
end
