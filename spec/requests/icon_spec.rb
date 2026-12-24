require "rails_helper"

RSpec.describe "The browser tab icon", type: :request do
  it "is the same leaf as the header's" do
    get "/sign_in"
    page = response.parsed_body
    icon = page.at_css("link[rel=icon][type='image/svg+xml']")["href"]
    leaf = page.css("header svg path").pluck("d")

    expect(leaf).not_to be_empty
    expect(Nokogiri::HTML5.fragment(Rails.public_path.join(icon.delete_prefix("/")).read).css("path").pluck("d")).to eq(leaf)
  end

  it "links only to icon files that exist" do
    get "/sign_in"
    icons = response.parsed_body.css("link[rel=icon], link[rel=apple-touch-icon]").pluck("href")

    expect(icons).to include("/icon.png", "/icon.svg")
    expect(icons.map { |icon| Rails.public_path.join(icon.delete_prefix("/")) }).to all(be_file)
  end
end
