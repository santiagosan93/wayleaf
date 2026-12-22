require "rails_helper"

RSpec.describe Ai::AnthropicAdapter do
  let(:schema) { { type: "object", properties: { summary: { type: "string" } } } }

  before do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("ANTHROPIC_API_KEY").and_return("test-key")
  end

  def message(stop_reason:, content:)
    {
      id: "msg_1", type: "message", role: "assistant", model: "claude-opus-5-5", content: content,
      stop_reason: stop_reason, stop_sequence: nil,
      usage: { input_tokens: 120, output_tokens: 30 }
    }.to_json
  end

  it "returns the parsed JSON and token usage" do
    stub_request(:post, %r{api.anthropic.com/v1/messages}).to_return(
      headers: { "content-type" => "application/json" },
      body: message(stop_reason: "end_turn", content: [ { type: "text", text: { summary: "Wendy sleeps." }.to_json } ])
    )

    reply = described_class.new.text(model: "claude-opus-5-5", prompt: "analyse", schema: schema)

    expect(reply.content).to eq("summary" => "Wendy sleeps.")
    expect(reply.usage).to eq(input_tokens: 120, output_tokens: 30)
  end

  it "reports a refusal instead of content" do
    stub_request(:post, %r{api.anthropic.com/v1/messages}).to_return(
      headers: { "content-type" => "application/json" },
      body: message(stop_reason: "refusal", content: [])
    )

    expect(described_class.new.text(model: "claude-opus-5-5", prompt: "analyse", schema: schema)).to be_refused
  end
end
