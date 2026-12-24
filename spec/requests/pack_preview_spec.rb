require "rails_helper"

RSpec.describe "Previewing and downloading a pack", type: :request do
  include ActiveJob::TestHelper

  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_peter_pan(uploader: alex) }
  let(:chapter) { book.chapters.find_by!(position: 2) }
  let(:shelf) { alex.shelve!(book) }
  let!(:mia) { shelf.reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5", score_mode: "team") }
  let!(:pack) { stored_pack(chapter) }

  before { get "/auth/google_oauth2/callback" }

  def preview_path(group = mia)
    "/reading_groups/#{group.id}/chapters/#{chapter.id}/pack"
  end

  def download(group = mia)
    get "#{preview_path(group)}/pdf"
    expect(response.media_type).to eq("application/pdf")
    response.body.b
  end

  def picture(position)
    pack.pictures.find_by!(position: position)
  end

  def leave_out(position, group: mia, on: true)
    patch "/reading_groups/#{group.id}/pictures/#{picture(position).id}", params: { on: on }
    expect(response).to have_http_status(:no_content)
  end

  def card(position)
    response.parsed_body.at_css("#picture_#{picture(position).id}")
  end

  it "shows every picture with a switch to leave it out, and a way to the PDF" do
    get preview_path

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.css("input[type=checkbox][name='left_out[]']").size).to eq(6)
    expect(response.parsed_body.at_css("a[href='#{preview_path}/pdf']").text).to eq("Download PDF")
    expect(card(2).text).to include("Leaving it out also drops Hold up the matching scene card")
  end

  it "links a ready chapter to its preview" do
    get "/reading_groups/#{mia.id}"

    expect(response.parsed_body.at_css("a[href='#{preview_path}']").text).to eq("Preview")
  end

  it "downloads every picture, named after the book and chapter" do
    data = download

    expect(picture_count(data)).to eq(6)
    expect(response.headers["content-disposition"]).to include("attachment", "peter-pan-chapter-2.pdf")
  end

  it "leaves a picture out of the PDF, along with the activities that need it, and keeps the choice" do
    leave_out(2)
    data = download

    expect(picture_count(data)).to eq(5)
    expect(body_text(data)).not_to include_wording("Picture 2", "Grown-up words for hold_up_the_scene_card", "Grown-up words for scene_cards_in_order")
    expect(body_text(data)).to include_wording("Picture 3", "Grown-up words for picture_walk")
    expect(picture_count(download)).to eq(5)

    get preview_path
    expect(card(2).at_css("input[type=checkbox]")["checked"]).to be_present
  end

  it "puts a picture back at no cost" do
    leave_out(2)
    leave_out(2, on: false)

    expect(picture_count(download)).to eq(6)
    expect(@fake_ai.calls).to eq(0)
  end

  it "keeps the choice to the group that made it" do
    leo = create_grown_up(email: "sam@example.com").shelve!(book).reading_groups.create!(name: "Leo", age_range: "4_5")
    other = shelf.reading_groups.create!(name: "Saturdays", age_range: "4_5")
    leave_out(2)

    expect(picture_count(download(other))).to eq(6)
    expect(leo.left_out_ids).to be_empty
    expect(pack.reload.state_for(leo.sections)).to eq(:ready)
  end

  it "makes a PDF with no pictures when every one is left out, and asks nobody to use one" do
    (1..6).each { |position| leave_out(position) }
    data = download

    expect(picture_count(data)).to eq(0)
    expect(body_text(data)).not_to include_wording("Picture 1", "picture_walk", "hold_up_the_scene_card")
    expect(body_text(data)).to include_wording("Chapter II", "Grown-up words for would_you_rather")
  end

  it "says beforehand which activities need at least one picture" do
    section = pack.pack_sections.find_by!(key: "after_reading")
    section.update!(activities: section.activities.map { |activity| activity["key"] == "whose_is_this" ? activity.merge("parts" => [ { "audience" => "grown_up", "text" => "Point to things in the pictures." } ]) : activity })

    get preview_path

    expect(response.parsed_body.text).to include("If you leave every picture out, Whose is this? will be left out too.")
  end

  it "covers only the chosen sections, and drops the scoring with the scored ones" do
    patch "/reading_groups/#{mia.id}/sections/during_reading", params: { on: false }
    data = download

    expect(body_text(data)).not_to include_wording("During reading", "listen_for_cues")
    expect(body_text(data)).to include_wording("After reading", "Grown-up words for what_happens_next")

    patch "/reading_groups/#{mia.id}/sections/before_reading", params: { on: false }
    expect(body_text(download)).not_to include_wording("Scoring")
  end

  it "keeps the pictures when no section is chosen" do
    mia.update!(sections: [])
    data = download

    expect(picture_count(data)).to eq(6)
    expect(body_text(data)).to include_wording("There are no activities in this pack")
    expect(body_text(data)).not_to include_wording("Scoring", "Grown-up words")
  end

  it "promises a reading guide only when the PDF has activities" do
    guide = "A reading guide on one page, then the kids' pages."
    pictures_only = "A title page, then the pictures. There are no activities in this pack."

    get preview_path
    expect(response.parsed_body.text.squish).to include(guide)
    expect(response.parsed_body.text.squish).not_to include(pictures_only)

    mia.update!(sections: [])
    get preview_path
    expect(response.parsed_body.text.squish).to include(pictures_only)
    expect(response.parsed_body.text.squish).not_to include(guide)
  end

  it "says there are no activities when the ticked parts have none left" do
    pack.pack_sections.each { |section| section.update!(activities: []) }

    get preview_path

    expect(response.parsed_body.text.squish).to include("There are no activities in this pack.")
  end

  it "changes only the scoring paragraph with the score mode" do
    team = body_text(download)
    mia.update!(score_mode: "everyone")
    everyone = body_text(download)

    expect(team).to include_wording("Scoring: one team, target", "Team score:")
    expect(everyone).to include_wording("Scoring: everyone for themselves")
    expect(everyone).not_to include_wording("one team", "Team score:")
    expect(everyone.split("Scoring").first).to eq(team.split("Scoring").first)
    expect(everyone.split("Scores:______________________________").last).to eq(team.split("Teamscore:______________________________").last)
  end

  it "lays the PDF out for the grown-up's paper size" do
    expect(page_sizes(download)).to eq([ PdfHelpers::PAGE_SIZES.fetch("a4") ])

    alex.update!(paper_size: "letter")
    expect(page_sizes(download)).to eq([ PdfHelpers::PAGE_SIZES.fetch("letter") ])
  end

  it "shows a refused picture with a try again button and leaves it and its activities out" do
    picture(2).image.purge
    picture(2).refused!

    get preview_path
    expect(card(2).text).to include("This picture couldn't be drawn.", "Try again")
    expect(card(2).at_css("input[type=checkbox]")).to be_nil

    data = download
    expect(picture_count(data)).to eq(5)
    expect(body_text(data)).not_to include_wording("hold_up_the_scene_card")
  end

  it "says which section couldn't be written and leaves it out" do
    pack.pack_sections.find_by!(key: "play").update!(status: :refused, activities: [])

    get preview_path
    expect(response.parsed_body.text).to include("Nothing could be written for Play")
    expect(body_text(download)).not_to include_wording("home_scavenger_hunt")
  end

  it "sends a section chosen after the pack was made back to the chapter list" do
    pack.pack_sections.find_by!(key: "play").destroy!

    [ preview_path, "#{preview_path}/pdf" ].each do |path|
      get path
      expect(response).to redirect_to("/reading_groups/#{mia.id}")
    end

    follow_redirect!
    expect(response.parsed_body.text).to include("That pack isn't ready yet.")
  end

  it "sends a chapter with no pack back to the chapter list" do
    get "/reading_groups/#{mia.id}/chapters/#{book.chapters.first.id}/pack"

    expect(response).to redirect_to("/reading_groups/#{mia.id}")
  end

  it "explains a book removed while the preview was open" do
    id = picture(2).id
    delete "/grown_up_books/#{shelf.id}"

    [ -> { get preview_path }, -> { get "#{preview_path}/pdf" }, -> { patch "/reading_groups/#{mia.id}/pictures/#{id}", params: { on: true } },
      -> { post "/reading_groups/#{mia.id}/pictures/#{id}/retry" } ].each do |request|
      request.call
      expect(response).to redirect_to("/")
      expect(flash[:notice]).to eq("That reading group has been removed.")
    end
  end

  it "shows nothing of another grown-up's pack" do
    mock_google_sign_in(email: "sam@example.com")
    get "/auth/google_oauth2/callback"

    [ preview_path, "#{preview_path}/pdf" ].each do |path|
      get path
      expect(response).to redirect_to("/")
    end

    patch "/reading_groups/#{mia.id}/pictures/#{picture(2).id}", params: { on: true }
    expect(response).to redirect_to("/")
    expect(LeftOutPicture.count).to eq(0)
  end

  it "takes no picture from another age range's pack" do
    mia.update!(age_range: "8_10")
    patch "/reading_groups/#{mia.id}/pictures/#{picture(2).id}", params: { on: true }

    expect(response).to redirect_to("/reading_groups/#{mia.id}")
    expect(LeftOutPicture.count).to eq(0)
  end

  it "answers a picture it can't read with a message instead of an error page" do
    picture(1).image.attach(io: StringIO.new("not a picture"), filename: "1.png", content_type: "image/png")
    get "#{preview_path}/pdf"

    expect(response).to redirect_to(preview_path)
    expect(flash[:alert]).to include("Picture 1 couldn't be read")
  end

  it "saves the choices without JavaScript, changing only the boxes this page changed" do
    leave_out(3)

    patch "#{preview_path}/left_out_pictures", params: { left_out: [ picture(2).id.to_s ], opened: [] }

    expect(mia.left_out_ids).to contain_exactly(picture(2).id, picture(3).id)
    expect(response).to redirect_to(preview_path)
  end
end
