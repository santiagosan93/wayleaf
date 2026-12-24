module Ai
  class Config
    PROVIDERS = %w[ anthropic google ].freeze
    TASKS = %w[ chapter_analysis reference_sheet scene_plan picture pack_section ].freeze

    def self.tasks
      Rails.application.config_for(:ai).to_h.stringify_keys
    end

    def self.provider_and_model(task)
      value = tasks.fetch(task.to_s) { raise ArgumentError, "config/ai.yml has no task #{task.inspect}" }
      parse(task.to_s, value)
    end

    def self.validate!
      all = tasks
      missing = TASKS - all.keys
      raise ArgumentError, "config/ai.yml is missing task #{missing.first.inspect}" if missing.any?

      all.each { |task, value| parse(task, value) }
    end

    def self.parse(task, value)
      provider, model = value.to_s.split(":", 2)
      unless PROVIDERS.include?(provider) && model.present?
        raise ArgumentError, "config/ai.yml task #{task.inspect} is #{value.inspect}; expected \"provider:model\" with provider one of #{PROVIDERS.join(", ")}"
      end

      [ provider, model ]
    end
    private_class_method :parse
  end
end
