require "rails_helper"

RSpec.describe Pdf::Reader do
  def read(path, **options)
    described_class.read(path, **options)
  end

  def titles(path)
    read(path).entries.map(&:title)
  end

  def refusal(reason)
    raise_error(Pdf::Unreadable, Pdf::Unreadable::REASONS.fetch(reason))
  end

  let(:chapter_titles) { PdfBuilder::DEFAULT_CHAPTERS.pluck(:title) }

  let(:named) do
    [ { title: "Down the Hole", body: "Alice sat by her sister on the bank." },
      { title: "The Pool of Tears", body: "Curiouser and curiouser, said Alice." },
      { title: "A Long Tale", body: "They were a queer looking party." } ]
  end

  it "returns the same shape as the EPUB reader, with no Gutenberg id and no cover" do
    book = read(build_pdf(bookmarks: true))

    expect(book).to have_attributes(title: "Tiny Tale", author: "A. Writer", gutenberg_id: nil, cover: nil)
    expect(book.entries.map(&:title)).to eq(chapter_titles)
    expect(book.entries.first.text).to start_with("Chapter 1. The Beginning\n\nIt was a quiet morning in the little house.\n\n")
  end

  describe "bookmarks" do
    def outline(*nodes)
      build_pdf(chapters: named, bookmarks: nodes)
    end

    def node(title, page, *children)
      { title: title, page: page, children: children.presence }.compact
    end

    it "cuts a chapter that starts mid-page at its heading, not at the page break" do
      book = read(build_pdf(chapters: named, bookmarks: true, new_pages: false, padding: 9))

      expect(book.entries.map(&:title)).to eq(named.pluck(:title))
      expect(book.entries[1].text).to start_with("The Pool of Tears\n\nCuriouser")
      expect(book.entries[0].text).not_to include("Curiouser")
    end

    it "takes the chapters inside parts and keeps each part's own entry" do
      path = outline(node("Part One", 1, node("Down the Hole", 1), node("The Pool of Tears", 2)), node("Part Two", 3, node("A Long Tale", 3)))

      expect(titles(path)).to eq(named.pluck(:title))
    end

    it "takes the chapters under a single bookmark for the whole book" do
      path = outline(node("Alice", 1, node("Down the Hole", 1), node("The Pool of Tears", 2), node("A Long Tale", 3)))

      expect(titles(path)).to eq(named.pluck(:title))
    end

    describe "a bookmark for the whole book with others beside it" do
      def whole_book(page)
        node("Alice in Wonderland", page, node("Down the Hole", 2), node("The Pool of Tears", 3), node("A Long Tale", 4))
      end

      def book_with(*nodes)
        chapters = [ { title: "Welcome", body: "Hello to you." }, *named, { title: "Extras", body: "Some games to play." } ]
        build_pdf(chapters: chapters, bookmarks: nodes, padding: 2)
      end

      it "takes the chapters under it, whatever stands beside it" do
        path = book_with(node("Cover", 1), whole_book(2), node("Extras", 5))

        expect(titles(path)).to eq([ "Cover", *named.pluck(:title), "Extras" ])
      end

      it "takes them when a prologue and an epilogue stand beside it" do
        path = book_with(node("Prologue", 1), whole_book(2), node("Epilogue", 5))

        expect(titles(path)).to eq([ "Prologue", *named.pluck(:title), "Epilogue" ])
      end

      it "takes them when the whole book's own bookmark leads nowhere" do
        path = book_with(node("Welcome", 1), whole_book(nil), node("Extras", 5))

        expect(titles(path)).to eq([ "Welcome", *named.pluck(:title), "Extras" ])
      end
    end

    it "keeps chapters that have no number whole and leaves their sections out of the list" do
      sections = [ node("A quiet morning", 1), node("A rabbit", 2) ]
      path = build_pdf(chapters: [ *named, *named ], padding: 2, bookmarks: [ node("Down the Hole", 1, *sections), node("The Pool of Tears", 3, node("Salt water", 4)), node("A Long Tale", 5) ])

      expect(titles(path)).to eq(named.pluck(:title))
    end

    it "leaves out the sections of the only chapter in a part" do
      path = outline(node("Part One", 1, node("Down the Hole", 1, node("A quiet morning", 1), node("A rabbit", 2))), node("Part Two", 3, node("A Long Tale", 3)))

      expect(titles(path)).to eq([ "Down the Hole", "A Long Tale" ])
    end

    it "names each chapter's part when the numbering starts again in the next one" do
      chapters = [ "Chapter 1. Down", "Chapter 2. Pool", "Chapter 1. Tale" ].map { |title| { title: title, body: "Alice sat by her sister." } }
      path = build_pdf(chapters: chapters, padding: 2, bookmarks: [
        node("Book One", 1, node("Chapter 1. Down", 1), node("Chapter 2. Pool", 2)),
        node("Book Two", 3, node("Chapter 1. Tale", 3))
      ])

      expect(titles(path)).to eq([ "Book One, Chapter 1. Down", "Book One, Chapter 2. Pool", "Book Two, Chapter 1. Tale" ])
    end

    it "keeps numbered chapters whole and leaves their sections out of the list" do
      path = build_pdf(bookmarks: [ node("Chapter 1. The Beginning", 1, node("A quiet morning", 1)), node("Chapter 2. The Middle", 2), node("Chapter 3. The End", 3) ])

      expect(titles(path)).to eq(chapter_titles)
    end

    it "falls through to the headings when there is one lone bookmark" do
      expect(titles(build_pdf(bookmarks: [ node("Tiny Tale", 1) ]))).to eq(chapter_titles)
    end

    it "falls through to the headings when every bookmark points to the same page" do
      path = build_pdf(bookmarks: [ node("Alpha", 1), node("Beta", 1), node("Gamma", 1) ])

      expect(titles(path)).to eq(chapter_titles)
    end

    it "falls through when the only bookmarks are for the cover, the contents and the parts" do
      path = build_pdf(bookmarks: [ node("Cover", 1), node("Contents", 2), node("Part One", 3) ])

      expect(titles(path)).to eq(chapter_titles)
    end

    it "keeps the pages before the first chapter as their own entry" do
      book = read(build_pdf(front: [ { title: "Preface", body: "A word before we start." } ], chapters: named, bookmarks: true))

      expect(book.entries.map(&:title)).to eq([ "Opening pages", *named.pluck(:title) ])
      expect(book.entries.first.text).to include("A word before we start.")
    end

    it "keeps an epilogue that has no bookmark inside the last chapter" do
      chapters = [ *named, { title: "Epilogue", body: "Years later she still remembered." } ]
      path = build_pdf(chapters: chapters, bookmarks: [ node("Down the Hole", 1), node("The Pool of Tears", 2) ])

      expect(read(path).entries.last.text).to include("A Long Tale", "Years later she still remembered.")
    end
  end

  describe "a printed table of contents" do
    it "finds the chapters when the printed page numbers are offset from the PDF's" do
      front = [ { title: "Preface", body: "A word before we start." }, { title: "About this copy", body: "It was typed by hand." } ]
      book = read(build_pdf(chapters: named, front: front, contents: true, page_offset: 3))

      expect(book.entries.map(&:title)).to eq([ "Opening pages", "Down the Hole", "The Pool of Tears", "A Long Tale" ])
      expect(book.entries.first.text).to include("Contents", "It was typed by hand.")
      expect(book.entries[1].text).to start_with("Down the Hole\n\nAlice sat by her sister")
      expect(book.entries[3].text).to start_with("A Long Tale\n\nThey were a queer looking party.")
    end

    it "gives up on a contents page whose titles aren't in the book" do
      path = RawPdf.write(RawPdf.page_drawing("BT /F1 12 Tf 40 500 Td (Contents) Tj 0 -20 Td (Nowhere ........ 2) Tj 0 -20 Td (Nothing ........ 3) Tj 0 -20 Td (#{prose(8)}) Tj ET"))

      expect { read(path) }.to refusal("no_chapters")
    end
  end

  describe "headings" do
    it "finds numbered headings without bookmarks or a contents page" do
      expect(titles(build_pdf)).to eq(chapter_titles)
    end

    it "joins a heading with the name on the line under it" do
      chapters = [ "IV", "V", "VI" ].map { |number| { title: "CHAPTER #{number}\nThe Room #{number}", body: "Nobody had been in here." } }

      expect(titles(build_pdf(chapters: chapters))).to eq([ "CHAPTER IV. The Room IV", "CHAPTER V. The Room V", "CHAPTER VI. The Room VI" ])
    end

    it "joins a heading that wraps onto a second line" do
      chapters = [ 1, 2 ].map { |number| { title: "Chapter #{number}. In Which the Very Long Name of the Chapter Wraps", body: "Nobody had been in here." } }

      expect(titles(build_pdf(chapters: chapters))).to eq(chapters.pluck(:title))
    end

    it "reads a raised ordinal as part of its own line" do
      document = Prawn::Document.new(page_size: "A5", margin: 50)

      [ "Chapter 1. The 50<sup>th</sup> Day", "Chapter 2. The End" ].each_with_index do |heading, index|
        document.start_new_page unless index.zero?
        document.text(heading, size: 17, align: :center, inline_format: true)
        document.move_down(24)
        document.text(prose(12), size: 15)
      end

      path = File.join(Dir.mktmpdir, "ordinal.pdf")
      document.render_file(path)

      expect(titles(path).first.delete(" ")).to eq("Chapter1.The50thDay")
    end

    it "passes over a list of chapters that has no page numbers, even where it runs onto a page without a title" do
      list = [ { title: "Contents", paragraphs: chapter_titles }, { title: nil, paragraphs: chapter_titles } ]
      book = read(build_pdf(front: list))

      expect(book.entries.map(&:title)).to eq([ "Opening pages", *chapter_titles ])
    end

    it "keeps a prologue and an epilogue as their own entries" do
      chapters = [ { title: "Prologue", body: "Before it all began." }, *PdfBuilder::DEFAULT_CHAPTERS, { title: "Epilogue", body: "Long after it was over." } ]

      expect(titles(build_pdf(chapters: chapters))).to eq([ "Prologue", *chapter_titles, "Epilogue" ])
    end

    it "keeps a prologue and an epilogue that have a name" do
      names = [ [ "Prologue: The Boy", "Epilogue: Home" ], [ "PROLOGUE. The Boy", "EPILOGUE. Home" ], [ "Prologue — “Who Am I?”", "Epilogue – 1912" ], [ "PROLOGUE THE BOY", "EPILOGUE HOME" ] ]

      names.each do |prologue, epilogue|
        chapters = [ { title: prologue, body: "Before it all began." }, *PdfBuilder::DEFAULT_CHAPTERS, { title: epilogue, body: "Long after it was over." } ]

        expect(titles(build_pdf(chapters: chapters, front: [ { title: "Tiny Tale", body: "By A. Writer" } ]))).to eq([ "Opening pages", prologue, *chapter_titles, epilogue ])
      end
    end

    it "doesn't take a sentence that starts with the word prologue, epilogue or interlude for a heading" do
      sentences = [
        "Prologue and all, the play ran for three hours.", "Epilogue: he wrote the word and underlined it twice.", "Interlude-like music filled the hall.",
        "Epilogue. The word hung in the air for a while.", "Prologues bored him.", "Prologue: “You are late,” said the actor, and he bowed."
      ]
      chapters = [ { title: "Chapter 1", paragraphs: sentences + [ prose(20) ] }, { title: "Chapter 2", paragraphs: [ prose(20) ] } ]

      expect(titles(build_pdf(chapters: chapters))).to eq([ "Chapter 1", "Chapter 2" ])
    end

    it "keeps part headings as their own entries and tells restarted chapter numbers apart by them" do
      chapters = [ "BOOK ONE", "Chapter 1", "Chapter 2", "BOOK TWO", "Chapter 1" ].map { |title| { title: title, body: "Alice sat by her sister." } }

      expect(titles(build_pdf(chapters: chapters)))
        .to eq([ "BOOK ONE", "BOOK ONE, Chapter 1", "BOOK ONE, Chapter 2", "BOOK TWO", "BOOK TWO, Chapter 1" ])
    end

    it "doesn't take a sentence that starts with the word chapter for a heading" do
      chapters = [ { title: "Chapter 1", paragraphs: [ "Chapter one of my life was over before it began.", "Chapter two of it began when I was 12", prose(30) ] }, { title: "Chapter 2", paragraphs: [ prose(30) ] } ]

      expect(titles(build_pdf(chapters: chapters))).to eq([ "Chapter 1", "Chapter 2" ])
    end
  end

  describe "headings that only their type size gives away" do
    def book_of(titles, **options)
      build_pdf(chapters: titles.map { |title| { title: title, body: "Alice sat by her sister." } }, padding: 2, **options)
    end

    def stray(*nodes)
      nodes.map { |title, page| { title: title, page: page } }
    end

    def with_headers(titles, size: 9)
      document = Prawn::Document.new(page_size: "A5", margin: 50)

      titles.each_with_index do |title, index|
        document.start_new_page unless index.zero?
        first = document.page_number
        document.text(title, size: 18)
        document.text(prose(60, from: index), size: 11)
        document.repeat((first + 1)..document.page_number, dynamic: true) { document.draw_text(yield(title, document.page_number), at: [ 0, document.bounds.top + 20 ], size: size) }
      end

      path = File.join(Dir.mktmpdir, "headed.pdf")
      document.render_file(path)
      path
    end

    def baking(steps, apart: false)
      drawn = steps.flat_map { |step| [ { large: step }, prose(3), *(:new_page if apart) ] }
      [ { title: "The Picnic", body: "They packed the basket." }, { title: "Baking Day", paragraphs: [ prose(6), *drawn, prose(6) ] }, { title: "Home Again", body: "It was late." } ]
    end

    let(:steps) { [ "1. Mix the Flour", "2. Beat the Eggs", "3. Warm the Oven", "4. Bake the Cake", "5. Eat It" ] }

    it "finds chapters whose name follows the number with only a space between" do
      [ [ "Chapter 1 The Beginning", "Chapter 2 The Middle", "Chapter 3 The End" ], [ "Chapter 1", "Chapter 2 The Middle", "Chapter 3" ],
        [ "Chapter One The Beginning", "Chapter Two “Who?”", "Chapter Three 1912 and After" ], [ "Chapter I, The Fox", "Chapter II, The Hen" ] ].each do |titles|
        expect(titles(book_of(titles))).to eq(titles)
      end
    end

    it "joins such a heading when it wraps, and drops its running header" do
      wrapped = [ 1, 2 ].map { |number| "Chapter #{number} In Which the Very Long Name of the Chapter Wraps" }
      expect(titles(book_of(wrapped))).to eq(wrapped)

      path = with_headers([ "Chapter 1 The Beginning", "Chapter 2 The Middle", "Chapter 3 The End" ]) { |title, page| "#{title.upcase} #{page}" }
      expect(titles(path)).to eq([ "Chapter 1 The Beginning", "Chapter 2 The Middle", "Chapter 3 The End" ])
    end

    it "doesn't take a sentence in the text's own size for one" do
      sentences = [ "Chapter 2 The Middle was the one he liked best.", "1. The Fox was first on his list.", "2. The Hen came next." ]
      chapters = [ 1, 2, 3 ].map { |number| { title: "Chapter #{number}", paragraphs: [ prose(8), *sentences, prose(8) ] } }

      expect(titles(build_pdf(chapters: chapters))).to eq([ "Chapter 1", "Chapter 2", "Chapter 3" ])
    end

    it "finds numbered chapters that never say the word chapter" do
      [ [ "1. The Fox", "2. The Hen" ], [ "1 The Fox", "2 The Hen", "3 The Owl", "4 The Bee" ], [ "I. The Fox", "II. The Hen", "III. The Owl" ], [ "One: The Fox", "Two: The Hen" ],
        [ "1. The Fox", "2. The Hen", "3. The Owl", "4. The Bee" ], %w[ I II III IV ], PdfBuilder::NUMBER_WORDS ].each do |chapters|
        expect(titles(book_of([ "Prologue", *chapters, "Epilogue" ]))).to eq([ "Prologue", *chapters, "Epilogue" ])
        expect(titles(book_of(chapters))).to eq(chapters)
      end
    end

    it "keeps the parts of such a book, whether the numbers carry on or start again" do
      expect(titles(book_of([ "Part One", "1. The Fox", "2. The Hen", "Part Two", "3. The Owl" ]))).to eq([ "Part One", "1. The Fox", "2. The Hen", "Part Two", "3. The Owl" ])
      expect(titles(book_of([ "Part One", "1", "2", "Part Two", "1", "2" ]))).to eq([ "Part One", "Part One, 1", "Part One, 2", "Part Two", "Part Two, 1", "Part Two, 2" ])
      expect(titles(book_of([ "Part One\n1. The Fox", "2. The Hen" ]))).to eq([ "Part One", "1. The Fox", "2. The Hen" ])
    end

    it "doesn't take a large running header that starts with the page number for a chapter on every page" do
      path = with_headers([ "1. The Fox", "2. The Hen", "3. The Owl" ], size: 15) { |_title, page| "#{page} The River Book" }

      expect(titles(path)).to eq([ "1. The Fox", "2. The Hen", "3. The Owl" ])
      expect(read(path).entries.map(&:text).join).not_to include("The River Book")
    end

    it "passes over an author's initials on the title page" do
      expect(titles(book_of([ "L. Frank Baum", "1. The Fox", "2. The Hen", "3. The Owl" ]))).to eq([ "Opening pages", "1. The Fox", "2. The Hen", "3. The Owl" ])
    end

    it "refuses a book where a prologue and an epilogue are all it finds" do
      expect { read(book_of([ "Prologue", "The Fox", "The Hen", "Epilogue" ])) }.to refusal("no_chapters")
    end

    it "refuses numbers that skip, start again or stand together, rather than guess" do
      [ [ "1. The Fox", "2. The Hen", "4. The Bee" ], [ "The Fox", "1. Morning", "2. Night", "The Hen", "1. Morning", "2. Night" ], [ "12 May", "13 May", "1912" ] ].each do |titles|
        expect { read(book_of([ "Prologue", *titles, "Epilogue" ])) }.to refusal("no_chapters")
      end

      expect { read(build_pdf(chapters: baking(steps))) }.to refusal("no_chapters")
    end

    it "passes over bookmarks that miss the chapters the headings show" do
      chapters = [ "Chapter 1", "Chapter 2", "Chapter 3" ]
      expect(titles(book_of(chapters, bookmarks: stray([ "Start of book", 1 ], [ "Reading group guide", 3 ])))).to eq(chapters)

      numbered = [ "1. The Fox", "2. The Hen", "3. The Owl", "4. The Bee" ]
      expect(titles(book_of([ *numbered, "Reading group guide" ], bookmarks: stray([ "Start of book", 1 ], [ "Reading group guide", 5 ])))).to eq(numbered)
    end

    it "passes over them in a short book, however many there are around the chapters" do
      chapters = [ "Chapter 1", "Chapter 2", "Chapter 3", "Chapter 4" ]
      around = stray([ "Start of book", 1 ], [ "The Island Itself", 2 ], [ "Reading group guide", 7 ], [ "Games to Play", 8 ])

      expect(titles(book_of([ "Tiny Tale", "The Island Itself", *chapters, "Reading group guide", "Games to Play" ], bookmarks: around))).to eq([ "Opening pages", *chapters ])
    end

    it "passes over a contents page that misses the chapters the headings show" do
      front = [ { title: "Contents", paragraphs: [ "The Island Itself . . . . . 3", "Questions for Your Class . . . . . 8" ] }, { title: "About This Copy", body: "It was typed by hand." }, { title: "The Island Itself", body: "Here it is." } ]
      chapters = [ *Array.new(4) { |index| { title: "Chapter #{index + 1}", body: "Alice sat." } }, { title: "Questions for Your Class", body: "What did you think?" } ]

      expect(titles(build_pdf(front: front, chapters: chapters, padding: 2))).to eq([ "Opening pages", "Chapter 1", "Chapter 2", "Chapter 3", "Chapter 4" ])
    end

    describe "in a book whose bookmarks list every chapter" do
      it "keeps the bookmarks when one line of the text is large" do
        [ "Chapter 4 The Secret", "Chapter 9", "1912", "12 May 1912", "7 Fox Lane" ].each do |line|
          chapters = PdfBuilder::DEFAULT_CHAPTERS.map { |chapter| { title: chapter[:title], paragraphs: [ prose(6), { large: line }, prose(6) ] } }

          expect(titles(build_pdf(chapters: chapters, bookmarks: true))).to eq(chapter_titles)
        end
      end

      it "keeps them over a recipe, on one page or a page for each step" do
        expect(titles(build_pdf(chapters: baking(steps), bookmarks: true, padding: 30))).to eq([ "The Picnic", "Baking Day", "Home Again" ])
        expect(titles(build_pdf(chapters: baking(steps, apart: true), bookmarks: true, padding: 30))).to eq([ "The Picnic", "Baking Day", "Home Again" ])
      end

      it "keeps them when one of the stories has numbered chapters of its own" do
        stories = [ "Story of a Fox", "Story of a Hen", *Array.new(6) { |index| "Chapter #{index + 1}" }, "Story of an Owl", "Story of a Bee", "Story of a Cat", "Story of a Dog", "Story of a Cow" ]
        listed = stray(*stories.each.with_index(1).reject { |title, _| title.start_with?("Chapter") })

        expect(titles(book_of(stories, bookmarks: listed))).to eq(listed.pluck(:title))
      end

      it "keeps them over numbered sections inside the chapters, whether the numbers carry on or start again" do
        [ ->(chapter, section) { (chapter * 3) + section }, ->(_chapter, section) { section } ].each do |numbering|
          chapters = named.each_with_index.map do |chapter, index|
            sections = (1..3).flat_map { |section| [ { large: "#{numbering.call(index, section)}. A Section" }, prose(20) ] }
            { title: chapter[:title], paragraphs: [ prose(4), *sections ] }
          end

          expect(titles(build_pdf(chapters: chapters, bookmarks: true))).to eq(named.pluck(:title))
        end
      end
    end
  end

  describe "running headers that name the chapter" do
    let(:paddings) { [ 1, 5, 14, 5, 1 ] }
    let(:numbers) { %w[ One Two Three Four Five ] }

    def headed(header, sizes: paddings, heading: ->(number) { "Chapter #{number}" }, opening_page: false, **options)
      document = Prawn::Document.new(page_size: "A5", margin: 50)

      sizes.each_with_index do |padding, index|
        document.start_new_page unless index.zero?
        first = document.page_number
        document.text(heading.call(numbers[index]), size: 18)
        document.text(story(index, padding), size: 11)
        draw_header(document, (opening_page ? first : first + 1)..document.page_number, **options) { |page| header.call(numbers[index], page) }
      end

      path = File.join(Dir.mktmpdir, "headed.pdf")
      document.render_file(path)
      path
    end

    def draw_header(document, pages, bottom: false, every: 1, size: 9)
      height = bottom ? -20 : document.bounds.top + 20

      document.repeat(pages.step(every).to_a, dynamic: true) { document.draw_text(yield(document.page_number), at: [ 0, height ], size: size) }
    end

    def story(index, padding)
      "It began on day #{index + 1}. #{prose(padding * 5, from: index)}"
    end

    def expect_only_the_chapters(path)
      entries = read(path).entries

      expect(entries.map(&:title)).to eq(numbers.map { |number| "Chapter #{number}" })
      expect(entries.map(&:text)).to eq(entries.each_with_index.map { |entry, index| "#{entry.title}\n\n#{story(index, paddings[index])}" })
    end

    {
      "the chapter and the page number" => ->(number, page) { "CHAPTER #{number.upcase} #{page}" },
      "a bar between the two" => ->(number, page) { "Chapter #{number} | #{page}" },
      "the page number first" => ->(number, page) { "#{page} Chapter #{number}" },
      "the chapter alone" => ->(number, _page) { "Chapter #{number}" }
    }.each do |name, header|
      it "drops one with #{name}, however short the chapter, at the top or the bottom, from the opening page or the next one" do
        expect_only_the_chapters(headed(header))
        expect_only_the_chapters(headed(header, opening_page: true))
        expect_only_the_chapters(headed(header, opening_page: true, bottom: true))
        expect_only_the_chapters(headed(header, every: 2))
        expect_only_the_chapters(headed(header, opening_page: true, size: 18))
        expect_only_the_chapters(headed(header, opening_page: true, size: 18, bottom: true))
      end
    end

    it "drops one that adds the chapter's name from the line under its heading" do
      headers = [ ->(number, page) { "CHAPTER #{number}: THE DAY #{number} #{page}".upcase }, ->(number, _page) { "CHAPTER #{number}: THE DAY #{number}".upcase } ]

      headers.each do |header|
        entries = read(headed(header, heading: ->(number) { "Chapter #{number}\nThe Day #{number}" })).entries

        expect(entries.map(&:title)).to eq(numbers.map { |number| "Chapter #{number}. The Day #{number}" })
        expect(entries.map(&:text).join).not_to include("CHAPTER")
      end
    end

    it "drops one that gives a chapter's name its heading leaves out" do
      expect_only_the_chapters(headed(->(number, page) { "Chapter #{number}: The Fox #{page}" }))
      expect_only_the_chapters(headed(->(number, page) { "Chapter #{number} The Fox #{page}" }))
    end

    it "drops the ones for a part and its chapters" do
      headers = ->(number, page) { page.even? ? "BOOK ONE" : "CHAPTER #{number.upcase}" }
      path = headed(headers, heading: ->(number) { number == "One" ? "Book One\nChapter One" : "Chapter #{number}" })

      expect(titles(path)).to eq([ "Book One", "Chapter One", "Chapter Two", "Chapter Three", "Chapter Four", "Chapter Five" ])
    end

    it "keeps the first heading when the headers look and sit just like it" do
      path = headed(->(number, _page) { "Chapter #{number}" }, heading: ->(_number) { "" }, sizes: [ 14, 14, 14, 14, 14 ], opening_page: true)

      expect(titles(path)).to eq(numbers.map { |number| "Chapter #{number}" })
    end

    it "doesn't start a chapter at a header when its opening page has no heading to read" do
      path = headed(->(number, page) { "Chapter #{number} | #{page}" }, heading: ->(_number) { "" }, sizes: [ 14, 14, 14, 14, 14 ])

      expect { read(path) }.to refusal("no_chapters")
    end

    it "keeps every real heading when the chapters are one or two pages long" do
      headings = [
        ->(number) { "Chapter #{number}" }, ->(number) { "Chapter #{numbers.index(number) + 1}: Day #{numbers.index(number) + 1}" }
      ]

      headings.product([ [ 1, 1, 1, 1, 1 ], [ 5, 5, 5, 5, 5 ] ]).each do |heading, sizes|
        path = headed(->(_number, page) { page.to_s }, heading: heading, sizes: sizes, opening_page: true)

        expect(titles(path)).to eq(numbers.map(&heading))
      end
    end

    it "keeps a heading that ends in a number when its header doesn't" do
      path = headed(->(number, _page) { "Chapter #{number}" }, heading: ->(number) { "Chapter #{number}: 1912" })

      expect(titles(path)).to eq(numbers.map { |number| "Chapter #{number}: 1912" })
    end

    it "keeps the headings of short parts that each start again at chapter 1" do
      numbered = [ "Chapter 1", "Chapter 2", "Chapter 1", "Chapter 2", "Chapter 1", "Chapter 1" ]
      chapters = numbered.map { |title| { title: title, body: "Alice sat by her sister." } }

      expect(titles(build_pdf(chapters: chapters, padding: 1))).to eq(numbered)
    end
  end

  describe "reading the text as prose" do
    let(:book) do
      chapters = [
        { title: "Chapter 1", paragraphs: [ "They walked along the won-\nderful river past a well-known mill and the well-\nknown bridge.", "It was a never-to-be-\nforgotten day." ] },
        { title: "Chapter 2", paragraphs: [ prose(60) ] }
      ]

      read(build_pdf(chapters: chapters, header: "The River Book", page_numbers: true))
    end

    it "joins words split at a line end and keeps the hyphen of compound words" do
      expect(book.entries.first.text).to eq(
        "Chapter 1\n\nThey walked along the wonderful river past a well-known mill and the well-known bridge.\n\nIt was a never-to-be-forgotten day."
      )
    end

    it "drops running headers and page numbers and keeps the paragraph across the page break whole" do
      expect(book.entries.last.text).to eq("Chapter 2\n\n#{prose(60)}")
      expect(book.entries.map(&:text).join).not_to include("The River Book")
    end
  end

  it "leaves out characters the file can't spell" do
    cmap = RawPdf.stream("1 begincodespacerange <00> <FF> endcodespacerange 2 beginbfchar <41> <FFFD> <42> <0042> endbfchar")
    objects = RawPdf.page_drawing("BT /F1 12 Tf 40 500 Td (AABed) Tj ET", forms: [ cmap ])
    objects[4] = "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /ToUnicode 6 0 R >>"

    lines = Pdf::ChildProcess.read(RawPdf.write(objects)).pages.first.map(&:text)

    expect(lines).to eq([ "Bed" ])
  end

  describe "the title and author" do
    def named_file(info, name)
      read(build_pdf(info: info, name: name), filename: name)
    end

    it "comes from the file name when the metadata is what a word processor left behind" do
      book = named_file({ Title: "Microsoft Word - draft.doc", Author: "admin" }, "the-secret-garden.pdf")

      expect(book).to have_attributes(title: "The Secret Garden", author: nil)
    end

    it "takes both from a file named Title by Author" do
      book = named_file({}, "Peter Pan by J. M. Barrie (1).pdf")

      expect(book).to have_attributes(title: "Peter Pan", author: "J. M. Barrie")
    end

    it "doesn't take an author from a title that only contains the word by" do
      expect(named_file({}, "Stand by Me.pdf")).to have_attributes(title: "Stand by Me", author: nil)
    end

    it "never calls a book Untitled" do
      expect(named_file({ Title: "Untitled" }, "untitled.pdf").title).to eq("PDF book")
    end

    it "clips long values as the EPUB reader does and drops control characters" do
      book = named_file({ Title: "Long " * 100, Author: "Ann\u0000Writer" }, "book.pdf")

      expect(book.title.length).to eq(200)
      expect(book.author).to eq("Ann Writer")
    end
  end

  describe "refusals" do
    def elapsed
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      yield
      Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    end

    it "refuses a password-protected PDF" do
      expect { read(build_pdf(user_password: "secret")) }.to refusal("locked")
    end

    it "refuses a PDF locked with a DRM scheme it can't open" do
      objects = [ *RawPdf.page_drawing(""), "<< /Filter /EBX_HANDLER /V 4 >>" ]

      expect { read(RawPdf.write(objects, trailer: "/Encrypt 6 0 R /ID [<00> <00>]")) }.to refusal("locked")
    end

    it "reads a PDF that only restricts printing and copying" do
      expect(titles(build_pdf(owner_password: "owner", bookmarks: true))).to eq(chapter_titles)
    end

    it "refuses a scan with no text at all" do
      expect { read(scanned_pdf) }.to refusal("scanned")
    end

    it "refuses a scan where only a few pages have text" do
      expect { read(scanned_pdf(pages: 10, text_pages: 2)) }.to refusal("scanned")
    end

    it "refuses a damaged PDF" do
      expect { read(damaged_pdf) }.to refusal("damaged")
    end

    it "refuses a book with no bookmarks, contents page or headings" do
      chapters = [ { title: nil, paragraphs: [ prose(80) ] } ]

      expect { read(build_pdf(chapters: chapters)) }.to refusal("no_chapters")
    end

    it "refuses more chapters than a grown-up could check" do
      stub_const("Books::MAX_ENTRIES", 2)

      expect { read(build_pdf) }.to refusal("too_many_chapters")
    end

    it "refuses too many pages" do
      limit_pdf(pages: 2)

      expect { read(build_pdf) }.to refusal("too_many_pages")
    end

    it "refuses too much text" do
      stub_const("Books::MAX_TEXT_CHARS", 100)

      expect { read(build_pdf) }.to refusal("too_much_text")
    end

    it "refuses at once forms that draw each other twice over, which would otherwise never finish" do
      shallow = nested_forms_pdf(levels: 12)
      deep = nested_forms_pdf(levels: 40)

      seconds = elapsed do
        expect { read(shallow) }.to refusal("too_complex")
        expect { read(deep) }.to refusal("too_complex")
      end

      expect(seconds).to be < 3
    end

    it "refuses a small file whose page unpacks to far more than a page holds" do
      path = RawPdf.write(RawPdf.page_drawing("1 " * 4_000_000))

      expect(File.size(path)).to be < 50_000
      expect { read(path) }.to refusal("too_complex")
    end

    it "refuses a file that unpacks to more than Wayleaf will hold, forms included" do
      limit_pdf(document_decoded_bytes: 5_000)
      form = RawPdf.stream("0 0 m " * 2_000, "/Type /XObject /Subtype /Form /BBox [0 0 100 100]")
      path = RawPdf.write(RawPdf.page_drawing("/Big Do", resources: "/XObject << /Big 6 0 R >>", forms: [ form ]))

      expect { read(path) }.to refusal("too_complex")
    end

    it "refuses a page with far more text than a page holds" do
      path = RawPdf.write(RawPdf.page_drawing("BT /F1 1 Tf 10 10 Td (#{'x' * 200_000}) Tj ET"))

      expect { read(path) }.to refusal("too_complex")
    end

    it "stops a parse that runs past the deadline" do
      stub_const("Pdf::ChildProcess::SCRIPT", "sleep 60")
      stub_const("Pdf::ChildProcess::DEADLINE_SECONDS", 0.3)

      path = build_pdf

      seconds = elapsed do
        expect { read(path) }.to refusal("too_slow")
      end

      expect(seconds).to be < 3
    end

    it "calls the file damaged when the parser dies without an answer" do
      stub_const("Pdf::ChildProcess::SCRIPT", "exit!(1)")

      expect { read(build_pdf) }.to refusal("damaged")
    end
  end
end
