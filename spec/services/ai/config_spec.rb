require "rails_helper"

RSpec.describe Ai::Config do
  def with_tasks(tasks)
    allow(described_class).to receive(:tasks).and_return(tasks.stringify_keys)
  end

  it "accepts the shipped config/ai.yml" do
    expect { described_class.validate! }.not_to raise_error
  end

  it "names the task and value when a task has no provider and model" do
    with_tasks(chapter_analysis: "claude-opus-5-5", reference_sheet: "google:gemini-3.1-flash-image")

    expect { described_class.validate! }.to raise_error(ArgumentError, /"chapter_analysis" is "claude-opus-5-5"/)
  end

  it "names the task and value when the provider is unknown" do
    with_tasks(chapter_analysis: "anthropic:claude-opus-5-5", reference_sheet: "openai:gpt-image")

    expect { described_class.validate! }.to raise_error(ArgumentError, /"reference_sheet" is "openai:gpt-image"/)
  end

  it "rejects an empty model" do
    with_tasks(chapter_analysis: "anthropic:", reference_sheet: "google:gemini-3.1-flash-image")

    expect { described_class.validate! }.to raise_error(ArgumentError, /"chapter_analysis"/)
  end

  it "rejects a missing task" do
    with_tasks(chapter_analysis: "anthropic:claude-opus-5-5")

    expect { described_class.validate! }.to raise_error(ArgumentError, /missing task "reference_sheet"/)
  end

  it "raises a clear error for a task that is not configured" do
    expect { Ai::Client.new(:nope) }.to raise_error(ArgumentError, /no task "nope"/)
  end
end
