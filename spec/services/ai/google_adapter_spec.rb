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

  it "returns the mime type of the image" do
    stub_request(:post, url).to_return(
      body: { candidates: [ { content: { parts: [ { inlineData: { mimeType: "image/jpeg", data: Base64.strict_encode64("jpg") } } ] } } ] }.to_json
    )

    expect(described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf").content_type).to eq("image/jpeg")
  end

  it "treats a safety block in the prompt feedback as a refusal" do
    stub_request(:post, url).to_return(body: { promptFeedback: { blockReason: "PROHIBITED_CONTENT" } }.to_json)

    expect(described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf")).to be_refused
  end

  it "raises on a server error so the job can retry" do
    stub_request(:post, url).to_return(status: 503, body: "busy")

    expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::Error, /503/)
  end

  %w[ SAFETY PROHIBITED_CONTENT IMAGE_SAFETY ].each do |reason|
    it "treats finish reason #{reason} as a refusal" do
      stub_request(:post, url).to_return(body: { candidates: [ { finishReason: reason } ] }.to_json)

      expect(described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf")).to be_refused
    end
  end

  [
    { candidates: [ { finishReason: "OTHER", content: { parts: [ { text: "hmm" } ] } } ] },
    { candidates: [ { finishReason: "MAX_TOKENS" } ] },
    { promptFeedback: { blockReason: "OTHER" } },
    {}
  ].each do |body|
    it "raises Ai::Error, not a refusal, for #{body.to_json}" do
      stub_request(:post, url).to_return(body: body.to_json)

      expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::Error, /no image/)
    end
  end

  it "turns a timeout into Ai::Error" do
    stub_request(:post, url).to_timeout

    expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::Error, /request failed/)
  end

  it "turns a dropped connection into Ai::Error" do
    stub_request(:post, url).to_raise(Errno::ECONNRESET)

    expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::Error, /request failed/)
  end

  it "turns an unparseable body into Ai::Error" do
    stub_request(:post, url).to_return(body: "<html>")

    expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::Error, /does not parse/)
  end
end
