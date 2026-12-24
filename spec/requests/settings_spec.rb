require "rails_helper"

RSpec.describe "Settings", type: :request do
  def sign_in(languages: nil)
    get "/auth/google_oauth2/callback", headers: { "Accept-Language" => languages }.compact
    GrownUp.sole
  end

  it "starts a grown-up from the United States on US Letter and anyone else on A4" do
    expect(sign_in(languages: "en-US,en;q=0.9").paper_size).to eq("letter")
    GrownUp.delete_all
    expect(sign_in(languages: "en-GB,en;q=0.9").paper_size).to eq("a4")
    GrownUp.delete_all
    expect(sign_in.paper_size).to eq("a4")
  end

  it "keeps the chosen size at the next sign-in" do
    sign_in(languages: "en-US").update!(paper_size: "a4")

    expect(sign_in(languages: "en-US").paper_size).to eq("a4")
  end

  it "shows the paper size and saves another" do
    grown_up = sign_in

    get "/settings"
    expect(response.parsed_body.at_css("input[type=radio][value=a4]")["checked"]).to be_present

    patch "/settings", params: { grown_up: { paper_size: "letter" }, opened: { paper_size: "a4" } }
    expect(response).to redirect_to("/settings")
    expect(grown_up.reload.paper_size).to eq("letter")
  end

  it "leaves another tab's change alone when this form changed nothing" do
    grown_up = sign_in
    grown_up.update!(paper_size: "letter")

    patch "/settings", params: { grown_up: { paper_size: "a4" }, opened: { paper_size: "a4" } }

    expect(grown_up.reload.paper_size).to eq("letter")
  end

  it "refuses a size Wayleaf doesn't print" do
    grown_up = sign_in

    patch "/settings", params: { grown_up: { paper_size: "a3" }, opened: { paper_size: "a4" } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(grown_up.reload.paper_size).to eq("a4")
  end
end
