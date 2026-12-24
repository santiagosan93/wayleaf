require "rails_helper"

RSpec.describe EnsureSheetJob do
  let(:book) { create_book(uploader: create_grown_up, title: "Peter Pan", gutenberg_id: 16, chapter_titles: [ "Chapter I", "Chapter II" ]) }
  let(:fake_ai) { @fake_ai }
  let(:peter) { book.subjects.find_by!(key: "peter_pan").looks.first }

  before { EnsureChapterAnalysedJob.perform_now(book.chapters.second.id) }

  it "draws and attaches a sheet for a look and age range" do
    described_class.perform_now(peter.id, "4_5")

    sheet = peter.sheets.find_by!(age_range: "4_5")
    expect(sheet).to be_drawn
    expect(sheet.image).to be_attached
    expect(fake_ai.image_prompts.first).to include("Peter Pan: slim boy").and include("Picture-book style for children aged 4 to 5")
  end

  it "keeps one sheet per age range" do
    described_class.perform_now(peter.id, "4_5")
    described_class.perform_now(peter.id, "11_13")

    expect(peter.sheets.pluck(:age_range)).to contain_exactly("4_5", "11_13")
    expect(fake_ai.image_prompts.last).to include("Storybook illustration for readers aged 11 to 13")
  end

  it "makes no calls the second time" do
    described_class.perform_now(peter.id, "4_5")

    expect { described_class.perform_now(peter.id, "4_5") }.not_to change { fake_ai.calls }
  end

  it "marks the sheet refused after three attempts that fail for good, and never asks again" do
    allow(fake_ai).to receive(:image).and_raise(Ai::Error, "Google returned 400")

    drain_jobs { described_class.perform_later(peter.id, "4_5") }
    described_class.perform_now(peter.id, "4_5")

    expect(fake_ai).to have_received(:image).exactly(InFlight::MOST_ATTEMPTS).times
    expect(peter.sheets.find_by!(age_range: "4_5")).to be_refused
  end

  it "keeps the sheet pending when the provider is busy on every retry, and draws it once the provider is back" do
    allow(fake_ai).to receive(:image).and_raise(Ai::Unavailable, "Google returned 429")

    drain_jobs do
      expect { described_class.perform_later(peter.id, "4_5") }.to raise_error(Ai::Unavailable, /429/)
    end

    expect(fake_ai).to have_received(:image).exactly(InFlight::MOST_ATTEMPTS).times
    expect(peter.sheets.find_by!(age_range: "4_5")).to be_pending

    allow(fake_ai).to receive(:image).and_call_original
    described_class.perform_now(peter.id, "4_5")

    expect(peter.sheets.find_by!(age_range: "4_5")).to be_drawn
  end

  it "retries a refused image once without names" do
    fake_ai.refuse_images_when { |prompt| prompt.include?("Peter") }

    described_class.perform_now(peter.id, "4_5")

    expect(fake_ai.image_prompts.size).to eq(2)
    expect(fake_ai.image_prompts.second).not_to include("Peter")
    expect(fake_ai.image_prompts.second).to include("character 3: slim boy")
    expect(peter.sheets.find_by!(age_range: "4_5")).to be_drawn
  end

  it "marks the sheet refused when the nameless retry is refused too, and never asks again" do
    fake_ai.refuse_images_when { |_prompt| true }

    described_class.perform_now(peter.id, "4_5")

    expect(fake_ai.image_prompts.size).to eq(2)
    sheet = peter.sheets.find_by!(age_range: "4_5")
    expect(sheet).to be_refused
    expect(sheet.image).not_to be_attached
    expect { described_class.perform_now(peter.id, "4_5") }.not_to change { fake_ai.calls }
  end

  it "tries once without names when Gemini answers in text only, then marks the sheet refused and never asks again" do
    Ai::Client.adapters = { "anthropic" => fake_ai, "google" => Ai::GoogleAdapter.new }
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("GEMINI_API_KEY").and_return("test-key")
    prompts = []

    stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.1-flash-image:generateContent").to_return do |request|
      prompts << JSON.parse(request.body).dig("contents", 0, "parts", 0, "text")
      { body: { candidates: [ { finishReason: "STOP", content: { parts: [ { text: "I can't draw that character." } ] } } ] }.to_json }
    end

    described_class.perform_now(peter.id, "4_5")
    described_class.perform_now(peter.id, "4_5")

    expect(prompts.size).to eq(2)
    expect(prompts.first).to include("Peter")
    expect(prompts.second).not_to include("Peter")
    expect(peter.sheets.find_by!(age_range: "4_5")).to be_refused
  end

  it "leaves the sheet pending when the provider fails, so a retry draws it" do
    allow(fake_ai).to receive(:image).and_raise(Ai::Unavailable, "Google returned 503")

    expect { described_class.perform_now(peter.id, "4_5") }.to have_enqueued_job(described_class)
    expect(peter.sheets.find_by!(age_range: "4_5")).to be_pending
  end

  it "names and types the attachment from the mime type the provider returned" do
    allow(fake_ai).to receive(:image).and_return(Ai::Reply.new(content: "jpeg-bytes", usage: {}, content_type: "image/jpeg"))

    described_class.perform_now(peter.id, "4_5")

    image = peter.sheets.find_by!(age_range: "4_5").image
    expect(image.filename.to_s).to eq("peter_pan-4_5.jpeg")
    expect(image.content_type).to eq("image/jpeg")
  end

  it "does nothing when the book was removed while the job was queued" do
    look_id = peter.id
    calls = fake_ai.calls
    book.destroy!

    expect { described_class.perform_now(look_id, "4_5") }.not_to raise_error
    expect(fake_ai.calls).to eq(calls)
  end
end
