module Ai
  class AnthropicAdapter
    MAX_TOKENS = 16_000
    TIMEOUT = 300
    TRANSIENT_ERRORS = [
      ::Anthropic::Errors::APIConnectionError,
      ::Anthropic::Errors::APITimeoutError,
      ::Anthropic::Errors::InternalServerError,
      ::Anthropic::Errors::RateLimitError,
      ::Anthropic::Errors::RequestTimeoutError
    ].freeze

    ACCOUNT_ERRORS = [
      ::Anthropic::Errors::AuthenticationError,
      ::Anthropic::Errors::PermissionDeniedError
    ].freeze
    NO_CREDIT = /credit balance/i
    SPEND_LIMIT = "spend_limit_reached"

    def text(model:, prompt:, schema:)
      message = create_message(model, prompt, schema)

      usage = { input_tokens: message.usage.input_tokens, output_tokens: message.usage.output_tokens }
      return Reply.new(content: nil, usage: usage) if message.stop_reason == :refusal
      raise Error, "Anthropic stopped at the token limit before finishing" if message.stop_reason == :max_tokens
      raise Error, "Anthropic could not match the schema" if message.stop_reason == :schema_enforcement_failed

      block = message.content.find { |candidate| candidate.type == :text }
      raise Error, "Anthropic returned no text block" unless block

      Reply.new(content: parse(block.text), usage: usage)
    end

    def image(model:, prompt:, references: [])
      raise Error, "Anthropic does not draw images"
    end

    private

      def create_message(model, prompt, schema)
        Timeout.timeout(TIMEOUT + 30) { send_message(model, prompt, schema) }
      rescue Timeout::Error
        raise Unavailable, "Anthropic did not answer in time"
      end

      def send_message(model, prompt, schema)
        client.beta.messages.create(
          model: model.to_sym,
          max_tokens: MAX_TOKENS,
          betas: [ "server-side-fallback-2026-07-01" ],
          fallbacks: :default,
          output_config: { effort: :high, format: { type: :json_schema, schema: schema } },
          messages: [ { role: "user", content: prompt } ]
        )
      rescue ::Anthropic::Errors::APIError => error
        refused = "Anthropic refused the account: #{error.message}"
        raise OutOfCredit.new(refused, model: "writing") if out_of_credit?(error)
        raise OutOfService, refused if ACCOUNT_ERRORS.any? { |account| error.is_a?(account) }
        raise Unavailable, "Anthropic failed: #{error.class}" if TRANSIENT_ERRORS.any? { |transient| error.is_a?(transient) }

        raise
      end

      def out_of_credit?(error)
        case error
        when ::Anthropic::Errors::PaymentRequiredError then true
        when ::Anthropic::Errors::BadRequestError then error.message.match?(NO_CREDIT)
        when ::Anthropic::Errors::RateLimitError then error.error_code.to_s.include?(SPEND_LIMIT)
        end
      end

      def parse(text)
        JSON.parse(text)
      rescue JSON::ParserError
        raise Error, "Anthropic returned JSON that does not parse"
      end

      def client
        @client ||= ::Anthropic::Client.new(api_key: ENV.fetch("ANTHROPIC_API_KEY"), timeout: TIMEOUT)
      end
  end
end
