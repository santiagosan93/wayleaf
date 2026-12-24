class BudgetStop < StandardError; end

class Meter
  OPUS_INPUT = 4.0
  OPUS_OUTPUT = 20.0
  IMAGE_INPUT = 0.5
  IMAGE_OUTPUT = 60.0
  IMAGE_FALLBACK = 0.067
  TEXT_RESERVE_OUTPUT_TOKENS = 16_000
  IMAGE_RESERVE = 0.10

  attr_reader :spent, :calls

  def initialize(cap, path)
    @cap = cap
    @spent = 0.0
    @calls = []
    @path = path
  end

  def guard!(kind, prompt)
    worst = kind == :text ? ((prompt.length / 3.0) * OPUS_INPUT + TEXT_RESERVE_OUTPUT_TOKENS * OPUS_OUTPUT) / 1_000_000 : IMAGE_RESERVE
    raise BudgetStop, "next #{kind} call could cost up to $#{worst.round(3)}; spent $#{@spent.round(3)} of $#{@cap}" if @spent + worst > @cap
  end

  def cost(kind, usage)
    return (usage[:input_tokens] * OPUS_INPUT + usage[:output_tokens] * OPUS_OUTPUT) / 1_000_000 if kind == :text
    return usage[:images] * IMAGE_FALLBACK unless usage[:promptTokenCount] || usage[:candidatesTokenCount]

    (usage[:promptTokenCount].to_i * IMAGE_INPUT + usage[:candidatesTokenCount].to_i * IMAGE_OUTPUT) / 1_000_000
  end

  def record(entry)
    @spent += entry[:cost]
    @calls << entry
    File.open(@path, "a") { |file| file.puts(entry.to_json) }
  end
end

class Guarded
  def initialize(real, meter)
    @real = real
    @meter = meter
  end

  def text(model:, prompt:, schema:)
    @meter.guard!(:text, prompt)
    $stdout.puts "#{Time.now.strftime('%H:%M:%S')} text call starts (#{prompt.length} chars)"
    @real.text(model: model, prompt: prompt, schema: schema)
  end

  def image(model:, prompt:, references: [])
    @meter.guard!(:image, prompt)
    $stdout.puts "#{Time.now.strftime('%H:%M:%S')} image call starts (#{references.size} references)"
    @real.image(model: model, prompt: prompt, references: references)
  end
end

