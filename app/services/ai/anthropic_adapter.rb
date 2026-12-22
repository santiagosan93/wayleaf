module Ai
  class AnthropicAdapter
    MAX_TOKENS = 16_000

    def text(model:, prompt:, schema:)
      message = client.beta.messages.create(
        model: model.to_sym,
        max_tokens: MAX_TOKENS,
        betas: [ "server-side-fallback-2026-07-01" ],
        fallbacks: :default,
        output_config: { effort: :high, format: { type: :json_schema, schema: schema } },
        messages: [ { role: "user", content: prompt } ]
      )

      usage = { input_tokens: message.usage.input_tokens, output_tokens: message.usage.output_tokens }
      return Reply.new(content: nil, usage: usage) if message.stop_reason == :refusal

      block = message.content.find { |candidate| candidate.type == :text }
      raise Error, "Anthropic returned no text block" unless block

      Reply.new(content: JSON.parse(block.text), usage: usage)
    end

    def image(model:, prompt:)
      raise Error, "Anthropic does not draw images"
    end

    private

      def client
        @client ||= ::Anthropic::Client.new(api_key: ENV.fetch("ANTHROPIC_API_KEY"))
      end
  end
end
