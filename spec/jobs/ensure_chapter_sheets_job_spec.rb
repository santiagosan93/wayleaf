require "rails_helper"

RSpec.describe EnsureChapterSheetsJob do
  include ActiveJob::TestHelper

  let(:book) { create_book(uploader: create_grown_up, gutenberg_id: 16, chapter_titles: [ "Chapter I", "Chapter II", "Chapter III" ]) }
  let(:fake_ai) { @fake_ai }

  def run_sheet_jobs
    perform_enqueued_jobs(only: EnsureSheetJob)
  end

  it "analyses chapters 1 and 2 and leaves a sheet for every subject present in chapter 2" do
    described_class.perform_now(book.chapters.second.id, "4_5")
    run_sheet_jobs

    expect(book.chapters.first(2).map { |chapter| chapter.reload.analyzed_at }).to all(be_present)
    expect(Sheet.joins(look: :subject).pluck("subjects.key")).to match_array(%w[ wendy nursery peter_pan ])
    expect(Sheet.all).to all(be_drawn)
    expect(fake_ai.text_prompts.size).to eq(2)
    expect(fake_ai.image_prompts.size).to eq(3)
  end

  it "makes zero calls the second time" do
    described_class.perform_now(book.chapters.second.id, "4_5")
    run_sheet_jobs
    calls = fake_ai.calls

    expect { described_class.perform_now(book.chapters.second.id, "4_5") }.not_to have_enqueued_job(EnsureSheetJob)
    expect(fake_ai.calls).to eq(calls)
  end

  it "never makes a sheet for a subject first introduced after the requested chapter" do
    EnsureChapterAnalysedJob.perform_now(book.chapters.third.id)
    fake_ai.image_prompts.clear

    described_class.perform_now(book.chapters.second.id, "4_5")
    run_sheet_jobs

    expect(Sheet.joins(look: :subject).pluck("subjects.key")).not_to include("captain_hook")
    expect(fake_ai.image_prompts.join).not_to include("Captain Hook")
  end

  it "uses the look that holds at the requested chapter" do
    EnsureChapterAnalysedJob.perform_now(book.chapters.third.id)

    described_class.perform_now(book.chapters.second.id, "4_5")
    run_sheet_jobs
    described_class.perform_now(book.chapters.third.id, "4_5")
    run_sheet_jobs

    wendy = book.subjects.find_by!(key: "wendy")
    expect(wendy.looks.map { |look| look.sheets.pluck(:age_range) }).to eq([ [ "4_5" ], [ "4_5" ] ])
    expect(Sheet.where(look: Look.where(subject: book.subjects.where.not(key: "wendy"))).count).to eq(3)
  end

  it "makes no sheet for a subject from chapter 1 that is absent from chapter 3" do
    described_class.perform_now(book.chapters.third.id, "4_5")
    run_sheet_jobs

    keys = Sheet.joins(look: :subject).pluck("subjects.key")
    expect(keys).to match_array(%w[ wendy peter_pan captain_hook ])
    expect(keys).not_to include("nana", "nursery")
    expect(fake_ai.image_prompts.join).not_to include("Nana")
  end

  it "reuses the sheet of a subject that is present again, without a new image call" do
    described_class.perform_now(book.chapters.second.id, "4_5")
    run_sheet_jobs
    fake_ai.image_prompts.clear

    described_class.perform_now(book.chapters.third.id, "4_5")
    run_sheet_jobs

    peter = book.subjects.find_by!(key: "peter_pan")
    expect(peter.looks.first.sheets.count).to eq(1)
    expect(fake_ai.image_prompts.size).to eq(2)
    expect(fake_ai.image_prompts.join).not_to include("Peter")
  end

  it "retries the whole job when a chapter analysis fails, so the new subjects get sheets" do
    real = fake_ai.method(:text)
    failures = 1

    allow(fake_ai).to receive(:text) do |**args|
      if args[:prompt].include?("=== CHAPTER 2") && failures.positive?
        failures -= 1
        raise Ai::Error, "Anthropic failed: Anthropic::Errors::InternalServerError"
      end

      real.call(**args)
    end

    perform_enqueued_jobs(only: [ described_class, EnsureSheetJob ]) do
      described_class.perform_later(book.chapters.second.id, "4_5")
    end

    expect(book.chapters.second.reload).to be_analysed
    expect(Sheet.joins(look: :subject).pluck("subjects.key")).to include("peter_pan")
    expect(Sheet.all).to all(be_drawn)
  end

  it "gives up after three failed attempts and leaves the analysis for a later request" do
    allow(fake_ai).to receive(:text).and_raise(Ai::Error, "Anthropic failed")

    perform_enqueued_jobs(only: described_class) do
      expect { described_class.perform_later(book.chapters.first.id, "4_5") }.to raise_error(Ai::Error)
    end

    expect(book.chapters.first.reload).not_to be_analysed
    expect(fake_ai).to have_received(:text).exactly(3).times
  end

  context "when Claude refuses a chapter" do
    before do
      real = fake_ai.method(:text)

      allow(fake_ai).to receive(:text) do |**args|
        args[:prompt].include?("=== CHAPTER 2") ? Ai::Reply.new(content: nil, usage: {}) : real.call(**args)
      end
    end

    it "records the refusal, makes no sheets and does not retry" do
      result = described_class.perform_now(book.chapters.third.id, "4_5")

      expect(result).to eq(:analysis_refused)
      expect(book.chapters.second.reload).to be_analysis_refused
      expect(book.chapters.second).not_to be_analysed
      expect(book.chapters.third.reload.analysis_refused_at).to be_nil
      expect(enqueued_jobs).to be_empty
      expect(Sheet.count).to eq(0)
    end

    it "never asks Claude again, for that chapter or a later one" do
      described_class.perform_now(book.chapters.second.id, "4_5")
      calls = fake_ai.calls

      expect(described_class.perform_now(book.chapters.second.id, "4_5")).to eq(:analysis_refused)
      expect(described_class.perform_now(book.chapters.third.id, "4_5")).to eq(:analysis_refused)
      expect(fake_ai.calls).to eq(calls)
    end

    it "still serves the chapters before the refused one" do
      expect(described_class.perform_now(book.chapters.first.id, "4_5")).to eq(:enqueued)
      expect { run_sheet_jobs }.to change { Sheet.drawn.count }.from(0)
    end
  end

  it "does nothing when the book was removed while the job was queued" do
    chapter_id = book.chapters.second.id
    book.destroy!

    expect { described_class.perform_now(chapter_id, "4_5") }.not_to raise_error
    expect(fake_ai.calls).to eq(0)
  end
end
