require "rails_helper"

RSpec.describe "Requests while an AI call is in progress", :concurrent, type: :request do
  include ActiveJob::TestHelper

  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_peter_pan(uploader: alex, gutenberg_id: nil) }
  let(:shelf) { alex.shelve!(book) }
  let(:chapter) { book.chapters.find_by!(position: 2) }
  let!(:mia) { shelf.reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5") }

  def response_while_ai_works(asked_for, job:, request:)
    asked = Queue.new
    answered = Queue.new
    held = false
    answered_in_time = false

    @fake_ai.on_ask do |name|
      next if held || name != asked_for

      held = true
      asked << true
      answered_in_time = answered.pop(timeout: 5) == :answered
    end

    session = signed_in_session

    concurrently(job, lambda do
      asked.pop(timeout: 5)
      request.call(session)
      answered << :answered
    end)

    raise "the request waited for the AI call to end" unless answered_in_time

    session.response
  end

  def remove_book
    ->(session) { session.delete grown_up_book_path(shelf) }
  end

  it "answers a Make pack click from a second group of the same age range while the scene plan is being made" do
    leo = shelf.reading_groups.create!(name: "Saturdays with Leo", age_range: "4_5")
    pack = make_pack(mia, chapter)
    pack.pictures.destroy_all
    pack.update!(scene_plan: nil)

    response = response_while_ai_works("peter_pan_chapter_2_scenes",
      job: -> { MakePackJob.perform_now(pack.id, mia.sections) },
      request: ->(session) { session.post reading_group_chapter_pack_path(leo, chapter) })

    expect(response).to have_http_status(:see_other)
    expect(pack.reload.scene_plan["scenes"]).to be_present
  end

  it "answers a Make pack click from a group of another age range while the chapter is being analysed" do
    zoe = shelf.reading_groups.create!(name: "Zoe and friends", age_range: "6_7")
    first = book.chapters.find_by!(position: 1)

    response = response_while_ai_works("peter_pan_chapter_1",
      job: -> { EnsureChapterAnalysedJob.perform_now(first.id) },
      request: ->(session) { session.post reading_group_chapter_pack_path(zoe, first) })

    expect(response).to have_http_status(:see_other)
    expect(first.reload).to be_analysed
  end

  it "removes the book while one of its sheets is being drawn" do
    EnsureChapterAnalysedJob.perform_now(chapter.id)
    look = book.subjects.find_by!(key: "peter_pan").looks.first

    response = response_while_ai_works("image", job: -> { EnsureSheetJob.perform_now(look.id, "4_5") }, request: remove_book)

    expect(response).to have_http_status(:see_other)
    expect(Book.exists?(book.id)).to be(false)
  end

  it "removes the book while one of its pictures is being drawn" do
    pack = make_pack(mia, chapter)
    pack.pictures.destroy_all

    response = response_while_ai_works("image", job: -> { EnsurePictureJob.perform_now(pack.id, 1) }, request: remove_book)

    expect(response).to have_http_status(:see_other)
    expect(Book.exists?(book.id)).to be(false)
  end

  it "removes the book while one of its pack sections is being written" do
    pack = make_pack(mia, chapter)
    pack.pack_sections.destroy_all

    response = response_while_ai_works("peter_pan_chapter_2_play", job: -> { EnsureSectionJob.perform_now(pack.id, "play") }, request: remove_book)

    expect(response).to have_http_status(:see_other)
    expect(Book.exists?(book.id)).to be(false)
  end
end
