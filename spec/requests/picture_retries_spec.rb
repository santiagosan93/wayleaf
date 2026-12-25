require "rails_helper"

RSpec.describe "Trying a refused picture again", type: :request do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_peter_pan(uploader: alex) }
  let(:chapter) { book.chapters.find_by!(position: 2) }
  let!(:mia) { alex.shelve!(book).reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5") }
  let!(:sam) { create_grown_up(email: "sam@example.com").shelve!(book).reading_groups.create!(name: "Sam's", age_range: "4_5") }
  let!(:pack) { stored_pack(chapter) }

  let!(:refused) do
    picture = pack.pictures.find_by!(position: 2)
    picture.image.purge
    picture.update!(status: :refused, attempts: InFlight::MOST_ATTEMPTS)
    picture
  end

  before { get "/auth/google_oauth2/callback" }

  def try_again(format: :turbo_stream)
    post "/reading_groups/#{mia.id}/pictures/#{refused.id}/retry", as: format
  end

  def card
    get "/reading_groups/#{mia.id}/chapters/#{chapter.id}/pack"
    response.parsed_body.at_css("#picture_#{refused.id}")
  end

  it "draws it, even after it used all its attempts, and includes it from then on" do
    try_again
    expect(response.body).to include("Trying this picture again…")

    perform_enqueued_jobs(only: RetryPictureJob)

    expect(refused.reload).to be_drawn
    expect(refused.image).to be_attached
    expect(@fake_ai.image_prompts.size).to eq(1)
    expect(picture_count(download)).to eq(6)
  end

  def download
    get "/reading_groups/#{mia.id}/chapters/#{chapter.id}/pack/pdf"
    response.body.b
  end

  it "keeps the finished pack ready and downloadable for every group while it is retried" do
    try_again

    [ mia, sam ].each { |group| expect(pack.reload.state_for(group.sections)).to eq(:ready) }
    expect(Packs::Status.of(sam, chapter)).to eq(:ready)
    expect(picture_count(download)).to eq(5)
  end

  it "asks for one call however often it is clicked" do
    3.times { try_again }

    expect(enqueued_jobs.count { |job| job["job_class"] == "RetryPictureJob" }).to eq(1)
  end

  it "says so when it is refused again, and can be tried once more" do
    @fake_ai.refuse_images_when { true }
    try_again
    perform_enqueued_jobs(only: RetryPictureJob)

    expect(refused.reload).to be_refused
    expect(card.text).to include("It was refused again.", "Try again")
  end

  it "stops spinning after an outage, offers the button again and pays for nothing more by itself" do
    @fake_ai.on_ask { raise Ai::Unavailable, "down" }
    try_again
    perform_enqueued_jobs(only: RetryPictureJob)

    expect(refused.reload).to be_refused
    expect(refused.retry_token).to be_nil
    expect(enqueued_jobs.pluck("job_class")).not_to include("RetryPictureJob")
    expect(card.text).to include("We couldn't reach the artist just now.", "Try again")
    expect(pack.reload.state_for(sam.sections)).to eq(:ready)
  end

  it "asks once and says the problem is ours when the AI account is out of service" do
    @fake_ai.on_ask { raise Ai::OutOfService, "Google returned 402" }
    try_again
    perform_enqueued_jobs(only: RetryPictureJob)

    expect(@fake_ai.image_prompts.size).to eq(1)
    expect(enqueued_jobs.pluck("job_class")).not_to include("RetryPictureJob")
    expect(card.text).to include("We can't draw pictures right now.", "The problem is on our side", "Try again")

    @fake_ai.on_ask { }
    try_again
    perform_enqueued_jobs(only: RetryPictureJob)
    expect(refused.reload).to be_drawn
  end

  it "says the image model is out of credit, uses no attempt and works once there is credit" do
    @fake_ai.on_ask { raise Ai::OutOfCredit.new("Google returned 402", model: "image") }
    try_again
    perform_enqueued_jobs(only: RetryPictureJob)

    expect(card.text.squish).to include("This picture couldn't be drawn. The image model has run out of credit. Please contact Santi to top it up. The rest of the pack still works.", "Try again")
    expect(card.text).not_to include("The problem is on our side")
    expect(refused.reload.attempts).to eq(InFlight::MOST_ATTEMPTS)

    @fake_ai.on_ask { }
    try_again
    perform_enqueued_jobs(only: RetryPictureJob)
    expect(refused.reload).to be_drawn
  end

  it "offers the button again when the job never finished, and ignores the old job" do
    try_again

    travel Picture::RETRY_FOR + 1.minute do
      expect(card.text).to include("Try again")
      try_again
    end

    perform_enqueued_jobs(only: RetryPictureJob)

    expect(@fake_ai.image_prompts.size).to eq(1)
    expect(refused.reload).to be_drawn
  end

  it "offers the button again at once when the job can't be queued" do
    allow(RetryPictureJob).to receive(:perform_later).and_raise(SolidQueue::Job::EnqueueError, "the queue is down")
    expect { try_again }.to raise_error(SolidQueue::Job::EnqueueError)
    expect(card.text).to include("Try again")

    allow(RetryPictureJob).to receive(:perform_later).and_call_original
    try_again

    expect(enqueued_jobs.count { |job| job["job_class"] == "RetryPictureJob" }).to eq(1)
  end

  it "goes back to the preview without JavaScript" do
    post "/reading_groups/#{mia.id}/pictures/#{refused.id}/retry"

    expect(response).to redirect_to("/reading_groups/#{mia.id}/chapters/#{chapter.id}/pack")
  end

  it "leaves a drawn picture alone" do
    drawn = pack.pictures.find_by!(position: 3)
    post "/reading_groups/#{mia.id}/pictures/#{drawn.id}/retry", as: :turbo_stream

    expect(enqueued_jobs.count { |job| job["job_class"] == "RetryPictureJob" }).to eq(0)
  end
end
