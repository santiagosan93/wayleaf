module Ai
  class Client
    CALL_EVENT = "call.ai"

    class << self
      attr_writer :adapters

      def adapters
        @adapters ||= ENV.fetch("WAYLEAF_FAKE_AI", "false") == "true" ? fake_adapters : real_adapters
      end

      def reset_adapters!
        @adapters = nil
      end

      private

        def real_adapters
          { "anthropic" => AnthropicAdapter.new, "google" => GoogleAdapter.new }
        end

        def fake_adapters
          fake = FakeAdapter.new
          { "anthropic" => fake, "google" => fake }
        end
    end

    def initialize(task)
      @task = task.to_s
      @provider, @model = Config.provider_and_model(@task)
    end

    def text(prompt:, schema:)
      call(:text) { adapter.text(model: @model, prompt: prompt, schema: schema) }
    end

    def image(prompt:, references: [])
      call(:image) { adapter.image(model: @model, prompt: prompt, references: references) }
    end

    private

      def adapter
        self.class.adapters.fetch(@provider)
      end

      def call(kind)
        ActiveSupport::Notifications.instrument(CALL_EVENT, task: @task, provider: @provider, model: @model, kind: kind) do |payload|
          reply = yield
          payload[:usage] = reply.usage
          payload[:refused] = reply.refused?
          reply
        end
      end
  end
end
