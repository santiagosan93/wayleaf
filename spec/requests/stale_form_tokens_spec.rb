require "rails_helper"

RSpec.describe "A tab whose form token went stale because the grown-up signed out and back in elsewhere" do
  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:group) { alex.shelve!(create_book(uploader: alex)).reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5") }
  let(:turbo_form) { { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" } }
  let(:message) { "This page was open too long. Check your changes and save again." }

  around do |example|
    ActionController::Base.allow_forgery_protection = true
    example.run
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  def sign_in
    mock_google_sign_in(name: alex.name, email: alex.email)
    get "/auth/google_oauth2/callback"
  end

  def token_on(path)
    get path
    Nokogiri::HTML(response.body).at("meta[name=csrf-token]")["content"]
  end

  def sign_out_and_back_in
    delete sign_out_path, params: { authenticity_token: token_on(root_path) }
    sign_in
  end

  before { sign_in }

  it "answers a Turbo form with the message and fresh tokens, keeping the page, and saves when it is sent again" do
    stale = token_on(edit_reading_group_path(group))
    sign_out_and_back_in
    fields = { reading_group: { name: "Typed in the old tab", age_range: "8_10" }, opened: { name: group.name, age_range: group.age_range } }

    patch reading_group_path(group), params: fields.merge(authenticity_token: stale), headers: turbo_form

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    stream = Nokogiri::HTML(response.body)
    expect(stream.at("turbo-stream[action=update][target=flash]").text).to include(message)
    fresh = stream.at("turbo-stream[action=replace][targets='input[name=authenticity_token]'] template input")["value"]
    expect(stream.at("turbo-stream[action=replace][targets='meta[name=csrf-token]'] template meta")["content"]).to be_present
    expect(group.reload.name).to eq("Bedtime with Mia")

    patch reading_group_path(group), params: fields.merge(authenticity_token: fresh), headers: turbo_form

    expect(response).to redirect_to(reading_group_path(group))
    expect(group.reload.name).to eq("Typed in the old tab")
  end

  it "keeps the group and the session when Remove group or Sign out is pressed with the stale token" do
    stale = token_on(reading_group_path(group))
    sign_out_and_back_in

    delete reading_group_path(group), params: { authenticity_token: stale }, headers: turbo_form
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include(message)

    delete sign_out_path, params: { authenticity_token: stale }, headers: turbo_form
    expect(response).to have_http_status(:unprocessable_entity)

    expect(ReadingGroup.exists?(group.id)).to be(true)
    get root_path
    expect(response).to have_http_status(:ok)
  end

  it "sends an autosave tick back to its page with the message, so the reloaded page shows what was saved" do
    page = reading_group_path(group)
    stale = token_on(page)
    sign_out_and_back_in

    patch reading_group_section_path(group, "play"), params: { on: false }, headers: { "X-CSRF-Token" => stale, "Accept" => "*/*", "Referer" => "http://www.example.com#{page}" }

    expect(response).to have_http_status(:see_other)
    expect(response).to redirect_to(page)
    follow_redirect!
    expect(response.body).to include(message)
    expect(group.reload.sections).to include("play")
  end

  it "sends a form sent without JavaScript back to its page with the message" do
    page = reading_group_path(group)
    stale = token_on(page)
    sign_out_and_back_in

    patch page, params: { authenticity_token: stale, reading_group: { sections: [ "" ] } }, headers: { "Referer" => "http://www.example.com#{page}" }

    expect(response).to redirect_to(page)
    follow_redirect!
    expect(response.body).to include(message)
    expect(group.reload.sections).to eq(ActivitySection.keys)
  end
end
