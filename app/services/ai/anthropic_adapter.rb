module Ai
  class AnthropicAdapter
    MAX_TOKENS = 16_000
    TRANSIENT_ERRORS = [
      ::Anthropic::Errors::APIConnectionError,
      ::Anthropic::Errors::InternalServerError,
      ::Anthropic::Errors::RateLimitError,
      ::Anthropic::Errors::RequestTimeoutError
    ].freeze

    def text(model:, prompt:, schema:)
      message = create_message(model, prompt, schema)

      usage = { input_tokens: message.usage.input_tokens, output_tokens: message.usage.output_tokens }
      return Reply.new(content: nil, usage: usage) if message.stop_reason == :refusal
      raise Error, "Anthropic stopped at the token limit before finishing" if message.stop_reason == :max_tokens

      block = message.content.find { |candidate| candidate.type == :text }
      raise Error, "Anthropic returned no text block" unless block

      Reply.new(content: parse(block.text), usage: usage)
    end

    def image(model:, prompt:, references: [])
      raise Error, "Anthropic does not draw images"
    end

    private

      def create_message(model, prompt, schema)
        client.beta.messages.create(
          model: model.to_sym,
          max_tokens: MAX_TOKENS,
          betas: [ "server-side-fallback-2026-07-01" ],
          fallbacks: :default,
          output_config: { effort: :high, format: { type: :json_schema, schema: schema } },
          messages: [ { role: "user", content: prompt } ]
        )
      rescue *TRANSIENT_ERRORS => error
        raise Error, "Anthropic failed: #{error.class}"
      end

      def parse(text)
        JSON.parse(text)
      rescue JSON::ParserError
        raise Error, "Anthropic returned JSON that does not parse"
      end

      def client
        @client ||= ::Anthropic::Client.new(api_key: ENV.fetch("ANTHROPIC_API_KEY"))
      end
  end
end
