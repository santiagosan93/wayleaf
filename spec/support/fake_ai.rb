class FakeAi
  PNG = "\x89PNG\r\n\x1a\nfake".b.freeze

  attr_reader :text_prompts, :text_schemas, :text_sections, :image_prompts, :image_references

  def self.section_of(schema)
    key = schema.dig(:properties, :activities, :items, :properties, :key, :enum)&.first
    key && Activity.find(key).section
  end

  def self.install!
    fake = new
    Ai::Client.adapters = { "anthropic" => fake, "google" => fake }
    fake
  end

  def initialize
    @text_prompts = []
    @text_schemas = []
    @text_sections = []
    @image_prompts = []
    @image_references = []
    @image_responder = ->(_prompt) { PNG }
    @text_amender = ->(_number, content) { content }
    @on_ask = ->(_name) { }
  end

  def calls
    text_prompts.size + image_prompts.size
  end

  def refuse_images_when(&condition)
    @image_responder = ->(prompt) { condition.call(prompt) ? nil : PNG }
  end

  def amend_text_replies(&amender)
    @text_amender = amender
  end

  def on_ask(&hook)
    @on_ask = hook
  end

  def remember(prompt:, schema:)
    @text_prompts << prompt
    @text_schemas << schema
    @text_sections << self.class.section_of(schema)
  end

  def text(model:, prompt:, schema:)
    remember(prompt: prompt, schema: schema)
    number = prompt[/=== CHAPTER (\d+)/, 1]
    name = fixture_name(number, prompt, schema)
    @on_ask.call(name)
    content = JSON.parse(Rails.root.join("spec/fixtures/ai/#{name}.json").read)
    Ai::Reply.new(content: @text_amender.call(number.to_i, content), usage: { input_tokens: 100, output_tokens: 50 })
  end

  def fixture_name(number, prompt, schema)
    properties = schema[:properties]
    return "peter_pan_chapter_#{number}" if properties.key?(:new_subjects)
    return "peter_pan_chapter_#{number}_scenes" if properties.key?(:scenes)

    "peter_pan_chapter_#{number}_#{self.class.section_of(schema)}"
  end

  def section_prompts(key = nil)
    text_prompts.zip(text_sections).filter_map { |prompt, section| prompt if section && (key.nil? || section == key) }
  end

  def section_prompt(key)
    section_prompts(key).first
  end

  def image(model:, prompt:, references: [])
    @image_prompts << prompt
    @image_references << references
    @on_ask.call("image")
    Ai::Reply.new(content: @image_responder.call(prompt), usage: { images: 1 })
  end
end

RSpec.configure do |config|
  config.before do
    @fake_ai = FakeAi.install!
  end

  config.after do
    Ai::Client.reset_adapters!
  end
end
