require "rails_helper"

RSpec.describe "JavaScript rules" do
  def timer_lines(pattern)
    Rails.root.glob(pattern).flat_map do |file|
      file.readlines.each_with_index.filter_map do |line, index|
        "#{file.relative_path_from(Rails.root)}:#{index + 1}: #{line.strip}" if line.match?(/\bset(Timeout|Interval)\b/)
      end
    end
  end

  it "keeps timers out of the app's JavaScript, which reacts to events and promises instead" do
    expect(timer_lines("app/javascript/**/*.js")).to be_empty
  end

  it "keeps timers out of the JavaScript the verify scripts run in the browser" do
    expect(timer_lines(".claude/skills/verify-wayleaf/scripts/**/*.{rb,sh}")).to be_empty
  end
end
