module PdfHelpers
  PAGE_SIZES = { "a4" => [ 595, 842 ], "letter" => [ 612, 792 ] }.freeze

  def pdf_pages(data)
    PDF::Reader.new(StringIO.new(data)).pages
  end

  def page_sizes(data)
    pdf_pages(data).map { |page| page.attributes[:MediaBox].last(2).map(&:round) }.uniq
  end

  def glyphs(page)
    receiver = PDF::Reader::PageTextReceiver.new
    page.walk(receiver)
    receiver.runs(merge: false, skip_overlapping: false, skip_zero_width: false)
  end

  def squash(text)
    text.to_s.gsub(/[[:space:]]+/, "")
  end

  def page_text(page)
    squash(glyphs(page).map(&:text).join)
  end

  def body_text(data)
    pdf_pages(data).map do |page|
      top = page.attributes[:MediaBox].last - 50
      squash(glyphs(page).select { |glyph| glyph.y > 40 && glyph.y < top }.map(&:text).join)
    end.join
  end

  def picture_count(data)
    pdf_pages(data).sum { |page| images_on(page).size }
  end

  def images_on(page)
    page.xobjects.values.select { |object| object.hash[:Subtype] == :Image }
  end

  def pages_marked(data, audience)
    pdf_pages(data).count { |page| page_text(page).include?(squash("For the #{audience}")) }
  end
end

RSpec::Matchers.define :include_wording do |*strings|
  match do |text|
    @missing = strings.flatten.reject { |string| text.include?(string.gsub(/[[:space:]]+/, "")) }
    @missing.empty?
  end

  match_when_negated do |text|
    @found = strings.flatten.select { |string| text.include?(string.gsub(/[[:space:]]+/, "")) }
    @found.empty?
  end

  failure_message { "the PDF is missing: #{@missing.inspect}" }
  failure_message_when_negated { "the PDF should not have: #{@found.inspect}" }
end

module StoredPackHelpers
  SCENES = 5

  def picture_bytes
    @picture_bytes ||= (Vips::Image.black(64, 64) + 120).cast(:uchar).write_to_buffer(".jpg")
  end

  def stored_pack(chapter, age_range: "4_5", sections: ActivitySection.keys, long: "", extra: {})
    pack = ChapterPack.for(chapter, age_range)
    pack.update!(scene_plan: stored_scene_plan, requested_sections: sections)
    pack.planned_pictures.each { |planned| draw_stored(pack.picture_for(planned)) }
    sections.each { |key| pack.pack_sections.create!(key: key, status: :written, activities: stored_activities(key, age_range, long: long, extra: extra)) }
    pack.reload
  end

  def stored_scene_plan
    scenes = (1..SCENES).map { |position| { "position" => position, "moment" => "Moment #{position}.", "names" => [ "Peter" ], "subject_keys" => [], "opening" => position == 1 } }

    { "scenes" => scenes, "coloring" => { "position" => SCENES + 1, "moment" => "Colour.", "names" => [ "Nana", "Michael Darling" ], "subject_keys" => [], "opening" => false } }
  end

  def draw_stored(picture)
    picture.image.attach(io: StringIO.new(picture_bytes), filename: "#{picture.position}.jpg", content_type: "image/jpeg")
    picture.drawn!
  end

  def stored_activities(section, age_range, long: "", extra: {})
    available = Activity::ALL.flat_map(&:needs).uniq.index_with(true)

    Activity.for(section: section, age_range: age_range, available: available).map do |entry|
      positions = entry.pictures == :opening ? [ 1 ] : (entry.pictures ? [ 2, 3 ] : [])
      parts = [
        { "audience" => "grown_up", "text" => [ "Grown-up words for #{entry.key}.", long, extra[entry.key] ].compact_blank.join(" ") },
        { "audience" => "kids", "text" => "Kids words for #{entry.key}" }
      ]

      { "key" => entry.key, "types" => entry.types, "parts" => parts, "picture_positions" => positions, "cue_words" => entry.cues ? [ "Peter" ] : [], "points" => entry.cues ? 5 : 0 }
    end
  end
end

RSpec.configure do |config|
  config.include PdfHelpers
  config.include StoredPackHelpers
end
