require "rails_helper"

RSpec.describe Ai::AnthropicAdapter do
  let(:schema) { { type: "object", properties: { summary: { type: "string" } } } }

  before do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("ANTHROPIC_API_KEY").and_return("test-key")
  end

  def message(stop_reason:, content:)
    {
      id: "msg_1", type: "message", role: "assistant", model: "claude-opus-5-6", content: content,
      stop_reason: stop_reason, stop_sequence: nil,
      usage: { input_tokens: 120, output_tokens: 30 }
    }.to_json
  end

  it "returns the parsed JSON and token usage" do
    stub_request(:post, %r{api.anthropic.com/v1/messages}).to_return(
      headers: { "content-type" => "application/json" },
      body: message(stop_reason: "end_turn", content: [ { type: "text", text: { summary: "Wendy sleeps." }.to_json } ])
    )

    reply = described_class.new.text(model: "claude-opus-5-6", prompt: "analyse", schema: schema)

    expect(reply.content).to eq("summary" => "Wendy sleeps.")
    expect(reply.usage).to eq(input_tokens: 120, output_tokens: 30)
  end

  it "reports a refusal instead of content" do
    stub_request(:post, %r{api.anthropic.com/v1/messages}).to_return(
      headers: { "content-type" => "application/json" },
      body: message(stop_reason: "refusal", content: [])
    )

    expect(described_class.new.text(model: "claude-opus-5-6", prompt: "analyse", schema: schema)).to be_refused
  end

  context "when the call goes wrong" do
    let(:url) { %r{api.anthropic.com/v1/messages} }
    let(:json) { { "content-type" => "application/json" } }

    before do
      allow(::Anthropic::Client).to receive(:new).and_wrap_original { |original, **options| original.call(**options, max_retries: 0) }
    end

    def call
      described_class.new.text(model: "claude-opus-5-6", prompt: "analyse", schema: schema)
    end

    it "turns a server error into Ai::Unavailable" do
      stub_request(:post, url).to_return(status: 500, headers: json, body: "{}")

      expect { call }.to raise_error(Ai::Unavailable, /InternalServerError/)
    end

    it "turns a rate limit into Ai::Unavailable" do
      stub_request(:post, url).to_return(status: 429, headers: json, body: "{}")

      expect { call }.to raise_error(Ai::Unavailable, /RateLimitError/)
    end

    [ 401, 403 ].each do |status|
      it "turns a #{status} into Ai::OutOfService, not out of credit" do
        stub_request(:post, url).to_return(status: status, headers: json, body: "{}")

        expect { call }.to raise_error(Ai::OutOfService, /#{status}/) { |error| expect(error.reason).to eq("out_of_service") }
      end
    end

    it "turns a 402 into Ai::OutOfCredit for the writing model" do
      stub_request(:post, url).to_return(status: 402, headers: json, body: { type: "error", error: { type: "billing_error", message: "There is an issue with billing." } }.to_json)

      expect { call }.to raise_error(Ai::OutOfCredit, /402/) { |error| expect(error.reason).to eq("writing_out_of_credit") }
    end

    it "turns a reached spend limit into Ai::OutOfCredit, not a rate limit to wait out" do
      body = { error: { type: "rate_limit_error", message: "limit reached", details: { error_code: "enforced_spend_limit_reached" } } }.to_json
      stub_request(:post, url).to_return(status: 429, headers: json, body: body)

      expect { call }.to raise_error(Ai::OutOfCredit, /limit reached/) { |error| expect(error.reason).to eq("writing_out_of_credit") }
    end

    it "turns an empty credit balance into Ai::OutOfCredit, and leaves other bad requests alone" do
      stub_request(:post, url).to_return(
        { status: 400, headers: json, body: { error: { type: "invalid_request_error", message: "Your credit balance is too low to access the Anthropic API." } }.to_json },
        { status: 400, headers: json, body: { error: { type: "invalid_request_error", message: "max_tokens is too large" } }.to_json }
      )

      expect { call }.to raise_error(Ai::OutOfCredit, /credit balance/) { |error| expect(error.reason).to eq("writing_out_of_credit") }
      expect { call }.to raise_error(::Anthropic::Errors::BadRequestError)
    end

    it "gives up on a call that never answers and raises Ai::Unavailable" do
      stub_const("Ai::AnthropicAdapter::TIMEOUT", -29.9)
      stub_request(:post, url).to_return { sleep 2 }

      expect { call }.to raise_error(Ai::Unavailable, /did not answer in time/)
    end

    it "turns a timeout into Ai::Unavailable" do
      stub_request(:post, url).to_timeout

      expect { call }.to raise_error(Ai::Unavailable, /Timeout|Connection/)
    end

    it "turns a dropped connection into Ai::Unavailable" do
      stub_request(:post, url).to_raise(Errno::ECONNRESET)

      expect { call }.to raise_error(Ai::Unavailable, /ConnectionError/)
    end

    it "treats a reply cut off at max_tokens as an error, not a refusal" do
      stub_request(:post, url).to_return(headers: json, body: message(stop_reason: "max_tokens", content: [ { type: "text", text: "{\"summary\": \"cut" } ]))

      expect { call }.to raise_error(Ai::Error, /token limit/)
    end

    it "treats a reply that never matched the schema as an error, even when it parses" do
      stub_request(:post, url).to_return(headers: json, body: message(stop_reason: "schema_enforcement_failed", content: [ { type: "text", text: "{}" } ]))

      expect { call }.to raise_error(Ai::Error, /match the schema/)
    end

    it "treats unparseable JSON as an error" do
      stub_request(:post, url).to_return(headers: json, body: message(stop_reason: "end_turn", content: [ { type: "text", text: "{not json" } ]))

      expect { call }.to raise_error(Ai::Error, /does not parse/)
    end

    it "does not swallow programmer errors" do
      allow(::Anthropic::Client).to receive(:new).and_raise(ArgumentError, "bad option")

      expect { call }.to raise_error(ArgumentError, "bad option")
    end
  end
end
