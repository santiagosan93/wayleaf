require "rails_helper"

RSpec.describe Ai::Client do
  it "sends a task to the adapter of the provider named in config and reports the call" do
    events = []
    subscription = ActiveSupport::Notifications.subscribe(described_class::CALL_EVENT) { |*args| events << ActiveSupport::Notifications::Event.new(*args).payload }

    described_class.new(:reference_sheet).image(prompt: "a leaf")

    expect(@fake_ai.image_prompts).to eq([ "a leaf" ])
    expect(events.first).to include(task: "reference_sheet", provider: "google", model: "gemini-3.1-flash-image", kind: :image, refused: false)
  ensure
    ActiveSupport::Notifications.unsubscribe(subscription)
  end

  it "reads the provider and model of each task from config/ai.yml" do
    tasks = Rails.application.config_for(:ai)

    expect(tasks[:chapter_analysis]).to eq("anthropic:claude-opus-5-6")
    expect(tasks[:reference_sheet]).to eq("google:gemini-3.1-flash-image")
  end
end
