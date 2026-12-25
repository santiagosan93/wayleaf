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

  it "sends the reference images before the prompt" do
    stub = stub_request(:post, url).with { |request|
      parts = JSON.parse(request.body).dig("contents", 0, "parts")
      parts.size == 2 && parts[0].dig("inlineData", "mimeType") == "image/png" && Base64.decode64(parts[0].dig("inlineData", "data")) == "sheet" && parts[1]["text"] == "a scene"
    }.to_return(body: { candidates: [ { content: { parts: [ { inlineData: { mimeType: "image/png", data: Base64.strict_encode64("x") } } ] } } ] }.to_json)

    described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a scene", references: [ Ai::Reference.new(bytes: "sheet", content_type: "image/png") ])

    expect(stub).to have_been_requested.once
  end

  it "returns the mime type of the image" do
    stub_request(:post, url).to_return(
      body: { candidates: [ { content: { parts: [ { inlineData: { mimeType: "image/jpeg", data: Base64.strict_encode64("jpg") } } ] } } ] }.to_json
    )

    expect(described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf").content_type).to eq("image/jpeg")
  end

  it "gives up on a call that never answers and raises Ai::Unavailable" do
    stub_const("Ai::GoogleAdapter::READ_TIMEOUT", -29.9)
    stub_request(:post, url).to_return { sleep 2 }

    expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::Unavailable, /request failed: Net::ReadTimeout/)
  end

  [ 408, 429, 500, 503 ].each do |status|
    it "raises Ai::Unavailable on a #{status}, so the attempt is not counted" do
      stub_request(:post, url).to_return(status: status, body: "busy")

      expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::Unavailable, /#{status}/) { |error| expect(error).not_to be_a(Ai::OutOfService) }
    end
  end

  [ 401, 402, 403 ].each do |status|
    it "raises Ai::OutOfService on a #{status}, because asking again can't help" do
      stub_request(:post, url).to_return(status: status, body: "credits are depleted")

      expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::OutOfService, /#{status}: credits are depleted/)
    end
  end

  %w[ API_KEY_INVALID FAILED_PRECONDITION ].each do |reason|
    it "raises Ai::OutOfService on a 400 that blames the account: #{reason}" do
      stub_request(:post, url).to_return(status: 400, body: { error: { code: 400, details: [ { reason: reason } ] } }.to_json)

      expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::OutOfService, /400/)
    end
  end

  [ 400, 404 ].each do |status|
    it "raises an Ai::Error that is not Ai::Unavailable on a #{status}, so the attempt counts" do
      stub_request(:post, url).to_return(status: status, body: "no")

      expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::Error, /#{status}/) { |error| expect(error).not_to be_a(Ai::Unavailable) }
    end
  end

  [
    { promptFeedback: { blockReason: "PROHIBITED_CONTENT" } },
    { promptFeedback: { blockReason: "OTHER" } },
    { candidates: [ { finishReason: "STOP", content: { parts: [ { text: "I can't draw that character." } ] } } ] },
    { candidates: [ { finishReason: "OTHER", content: { parts: [ { text: "hmm" } ] } } ] },
    { candidates: [ { finishReason: "SAFETY" } ] },
    { candidates: [ { finishReason: "IMAGE_SAFETY" } ] },
    { candidates: [ { finishReason: "IMAGE_OTHER" } ] },
    { candidates: [ { finishReason: "NO_IMAGE" } ] },
    { candidates: [ { finishReason: "IMAGE_RECITATION" } ] },
    { candidates: [ { finishReason: "RECITATION" } ] },
    { candidates: [ { finishReason: "MAX_TOKENS" } ] },
    {}
  ].each do |body|
    it "treats a reply with no image as a refusal: #{body.to_json}" do
      stub_request(:post, url).to_return(body: body.to_json)

      expect(described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf")).to be_refused
    end
  end

  it "turns a timeout into Ai::Unavailable" do
    stub_request(:post, url).to_timeout

    expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::Unavailable, /request failed/)
  end

  it "turns a dropped connection into Ai::Unavailable" do
    stub_request(:post, url).to_raise(Errno::ECONNRESET)

    expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::Unavailable, /request failed/)
  end

  it "turns an unparseable body into Ai::Error" do
    stub_request(:post, url).to_return(body: "<html>")

    expect { described_class.new.image(model: "gemini-3.1-flash-image", prompt: "a leaf") }.to raise_error(Ai::Error, /does not parse/)
  end
end
