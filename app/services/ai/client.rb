module Ai
  class Client
    CALL_EVENT = "call.ai"

    class << self
      attr_writer :adapters

      def adapters
        @adapters ||= { "anthropic" => AnthropicAdapter.new, "google" => GoogleAdapter.new }
      end

      def reset_adapters!
        @adapters = nil
      end
    end

    def initialize(task)
      @task = task.to_s
      @provider, @model = Rails.application.config_for(:ai).fetch(@task.to_sym).split(":", 2)
    end

    def text(prompt:, schema:)
      call(:text) { adapter.text(model: @model, prompt: prompt, schema: schema) }
    end

    def image(prompt:)
      call(:image) { adapter.image(model: @model, prompt: prompt) }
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
