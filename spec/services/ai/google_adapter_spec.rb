require "rails_helper"

RSpec.describe Ai::GoogleAdapter do
  let(:url) { "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.1-flash-image:generateContent" }

  before { allow(ENV).to receive(:fetch).and_call_original }
  before { allow(ENV).to receive(:fetch).with("GEMINI_API_KEY").and_return("test-key") }

  it "returns the image bytes and counts one image" do
    bytes = "png-bytes"
    stub = stub_request(:post, url).with(headers: { "x-goog-api-key" => "test-key" }).to_return(
      body: { candidates: [ { content: { parts: [ { inlineData: { mimeType: "image/png", data: Base64.strict_encode64(bytes) } } ] } } ] }.to_json
    )

    reply = described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf")

    expect(reply.content).to eq(bytes)
    expect(reply.usage).to include(images: 1)
    expect(stub).to have_been_requested.once
  end

  it "treats an answer without an image as a refusal" do
    stub_request(:post, url).to_return(body: { promptFeedback: { blockReason: "PROHIBITED_CONTENT" } }.to_json)

    expect(described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf")).to be_refused
  end

  it "raises on a server error so the job can retry" do
    stub_request(:post, url).to_return(status: 503, body: "busy")

    expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::Error, /503/)
  end
end
