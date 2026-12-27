module ChapterListHelpers
  ROW_LABELS = [ "Ready", "Locked", "Making", "can't be made" ].freeze

  def label_of(row)
    return "Make pack" if row.at_css("button")

    ROW_LABELS.find { |label| row.text.include?(label) }
  end

  def offered(group)
    get reading_group_path(group)
    labels_shown
  end

  def caught_up(group)
    get reading_group_chapter_list_path(group)
    labels_shown
  end

  def sent_live(group)
    capture_turbo_stream_broadcasts(group).to_h { |stream| [ stream["target"], label_of(stream) ] }
  end

  private

    def labels_shown
      response.parsed_body.css("li[id^=chapter_]").map { |row| label_of(row) }
    end
end

RSpec.configure do |config|
  config.include ChapterListHelpers, type: :request
end
