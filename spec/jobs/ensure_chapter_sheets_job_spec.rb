require "rails_helper"

RSpec.describe EnsureChapterSheetsJob do
  include ActiveJob::TestHelper

  let(:book) { create_book(uploader: create_grown_up, gutenberg_id: 16, chapter_titles: [ "Chapter I", "Chapter II", "Chapter III" ]) }
  let(:fake_ai) { @fake_ai }

  def run_sheet_jobs
    perform_enqueued_jobs(only: EnsureSheetJob)
  end

  it "analyses chapters 1 and 2 and leaves a sheet for every subject they introduce" do
    described_class.perform_now(book.chapters.second.id, "4_5")
    run_sheet_jobs

    expect(book.chapters.first(2).map { |chapter| chapter.reload.analyzed_at }).to all(be_present)
    expect(Sheet.joins(look: :subject).where(subjects: { book_id: book.id }).count).to eq(4)
    expect(Sheet.all).to all(be_drawn)
    expect(fake_ai.text_prompts.size).to eq(2)
    expect(fake_ai.image_prompts.size).to eq(4)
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
    expect(Sheet.where(look: Look.where(subject: book.subjects.where.not(key: "wendy"))).count).to eq(4)
  end
end
