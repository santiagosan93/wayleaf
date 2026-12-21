require "rails_helper"

RSpec.describe "Auth callback" do
  it "is not found for a provider other than Google" do
    get "/auth/github/callback"

    expect(response).to have_http_status(:not_found)
  end
end
