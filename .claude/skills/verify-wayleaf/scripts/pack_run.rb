require "json"
require "fileutils"
require_relative "ai_meter"

out = ENV.fetch("AI_RUN_OUT")
cap = ENV.fetch("AI_RUN_CAP", 3.0).to_f
age_range = ENV.fetch("AI_RUN_AGE_RANGE", "4_5")
warm = ENV.fetch("AI_RUN_WARM", "true") == "true"
$stdout.sync = true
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
chapter = book.chapters.find_by!(position: Integer(ENV.fetch("AI_RUN_CHAPTER", 1)))
shelf = GrownUpBook.find_by!(book: book)
group = shelf.reading_groups.find_by(age_range: age_range) || shelf.reading_groups.create!(name: "Bedtime with Mia", age_range: age_range)
second = shelf.reading_groups.where(age_range: age_range).where.not(id: group.id).first || shelf.reading_groups.create!(name: "Saturdays with Leo", age_range: age_range)
stopped = nil

run = lambda do |label|
  before = meter.calls.size
  money = meter.spent
  started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  outcome = nil
  3.times do |attempt|
    outcome = Packs::Request.call(group, chapter)
    break
  rescue BudgetStop => error
    stopped = error.message
    break
  rescue Ai::Error, NotImplementedError => error
    puts "attempt #{attempt + 1} failed: #{error.class}: #{error.message.first(120)}; trying again"
    [ Sheet, Picture, PackSection ].each { |model| model.pending.update_all(updated_at: 10.minutes.ago) }
    ChapterPack.find_each(&:stop_working!)
    sleep 20
  end
  seconds = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).round(1)
  puts "#{label}: #{outcome.inspect}, #{meter.calls.size - before} API calls, #{seconds}s, $#{(meter.spent - money).round(3)}, running total $#{meter.spent.round(3)}"
  { label: label, outcome: outcome, calls: meter.calls.size - before, seconds: seconds, cost: (meter.spent - money).round(4) }
end

runs = [ run.call("cold pack (no sheets, no analysis)") ]
pack = ChapterPack.find_by(chapter: chapter, age_range: age_range)

second_group = nil
if pack && !stopped
  before = meter.calls.size
  second_group = { state: Packs::Status.for(second)[chapter.id], request: Packs::Request.call(second, chapter), new_calls: meter.calls.size - before }
  puts "second group: #{second_group}"
end

if warm && pack && !stopped
  pack.destroy!
  runs << run.call("warm pack (sheets and analysis kept)")
  pack = ChapterPack.find_by(chapter: chapter, age_range: age_range)
end

pictures = pack ? pack.pictures.to_a : []
FileUtils.mkdir_p(File.join(out, "pictures"))
pictures.each { |picture| File.binwrite(File.join(out, "pictures", "#{picture.position}-#{picture.kind}.png"), picture.image.download) if picture.drawn? }

by_task = meter.calls.group_by { |call| [ call[:task], call[:refused] ] }.map do |(task, refused), calls|
  { task: task, refused: refused, calls: calls.size, cost: calls.sum { |call| call[:cost] }.round(4), avg_cost: (calls.sum { |call| call[:cost] } / calls.size).round(4), avg_seconds: (calls.sum { |call| call[:seconds] } / calls.size).round(1) }
end

summary = {
  stopped_for_budget: stopped, total_cost: meter.spent.round(4), cap: cap, runs: runs, second_group: second_group,
  scene_plan: pack&.scene_plan,
  pictures: pictures.map { |picture| [ picture.position, picture.kind, picture.status, picture.plan["names"] ] },
  sections: pack ? pack.pack_sections.map { |section| [ section.key, section.status, section.activities.map { |activity| activity["key"] } ] } : [],
  sheets: Sheet.joins(look: :subject).where(subjects: { book_id: book.id }, age_range: age_range).map { |sheet| [ sheet.look.subject.key, sheet.status ] },
  cost_by_task: by_task
}
File.write(File.join(out, "summary.json"), JSON.pretty_generate(summary))
puts JSON.pretty_generate(summary.except(:scene_plan, :sections))
