require "json"
require "fileutils"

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
    @real.text(model: model, prompt: prompt, schema: schema)
  end

  def image(model:, prompt:)
    @meter.guard!(:image, prompt)
    @real.image(model: model, prompt: prompt)
  end
end

out = ENV.fetch("AI_RUN_OUT")
cap = ENV.fetch("AI_RUN_CAP", 3.0).to_f
age_range = ENV.fetch("AI_RUN_AGE_RANGE", "4_5")
FileUtils.mkdir_p(out)
log = File.join(out, "calls.jsonl")
FileUtils.rm_f(log)
meter = Meter.new(cap, log)

Ai::Client.adapters = Ai::Client.adapters.transform_values { |adapter| Guarded.new(adapter, meter) }
ActiveJob::Base.queue_adapter = :inline

ActiveSupport::Notifications.subscribe(Ai::Client::CALL_EVENT) do |event|
  payload = event.payload
  next unless payload[:usage]

  usage = payload[:usage].symbolize_keys
  meter.record(task: payload[:task], kind: payload[:kind], model: payload[:model], refused: payload[:refused], seconds: (event.duration / 1000).round(1), usage: usage, cost: meter.cost(payload[:kind], usage).round(5))
end

book = Book.find_by!(gutenberg_id: 16)
chapter = book.chapters.find_by!(position: Integer(ENV.fetch("AI_RUN_CHAPTER", 2)))
stopped = nil

run = lambda do |label|
  before = meter.calls.size
  started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  begin
    EnsureChapterSheetsJob.perform_now(chapter.id, age_range)
  rescue BudgetStop => error
    stopped = error.message
  end
  seconds = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).round(1)
  made = meter.calls.size - before
  puts "#{label}: #{made} API calls, #{seconds}s, running total $#{meter.spent.round(3)}"
  { label: label, calls: made, seconds: seconds }
end

first = run.call("run 1")
second = stopped ? nil : run.call("run 2")

subjects = book.subjects.includes(:first_chapter).order(:id)
sheets = Sheet.joins(look: :subject).where(subjects: { book_id: book.id }, age_range: age_range).includes(look: { subject: :first_chapter })
unfinished = subjects.reject { |subject| sheets.any? { |sheet| sheet.look.subject_id == subject.id && sheet.finished? } }
late = sheets.select { |sheet| sheet.look.subject.first_chapter.position > chapter.position }

FileUtils.mkdir_p(File.join(out, "sheets"))

sheets.each do |sheet|
  next unless sheet.drawn?

  File.binwrite(File.join(out, "sheets", "#{sheet.look.subject.key}-ch#{sheet.look.from_chapter.position}.png"), sheet.image.download)
end

by_task = meter.calls.group_by { |call| [ call[:task], call[:refused] ] }.map do |(task, refused), calls|
  { task: task, refused: refused, calls: calls.size, cost: calls.sum { |call| call[:cost] }.round(4), avg_cost: (calls.sum { |call| call[:cost] } / calls.size).round(4), avg_seconds: (calls.sum { |call| call[:seconds] } / calls.size).round(1) }
end

summary = {
  stopped_for_budget: stopped,
  total_cost: meter.spent.round(4),
  cap: cap,
  runs: [ first, second ].compact,
  subjects: subjects.map { |subject| [ subject.key, subject.kind, subject.first_chapter.position ] },
  sheets: sheets.map { |sheet| [ sheet.look.subject.key, sheet.look.from_chapter.position, sheet.status ] },
  subjects_without_finished_sheet: unfinished.map(&:key),
  sheets_for_later_subjects: late.map { |sheet| sheet.look.subject.key },
  cost_by_task: by_task
}
File.write(File.join(out, "summary.json"), JSON.pretty_generate(summary))
puts JSON.pretty_generate(summary)
