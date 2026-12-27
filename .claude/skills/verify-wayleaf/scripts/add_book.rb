require "capybara"
require "selenium-webdriver"
require "fileutils"
require_relative "library_setup"

sub = ARGV.fetch(0, "add-book")
out = File.join(ENV.fetch("VERIFY_EVIDENCE"), sub)
books_dir = ENV.fetch("BOOKS_DIR")
FileUtils.mkdir_p(out)

Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = 20

BOOKS = [
  { file: "gutenberg-16-peter-pan.epub", slug: "peter-pan", title: "Peter Pan", chapters: 17, real: /\AChapter [IVXL]+\./, catalog: true },
  { file: "gutenberg-55-oz.epub", slug: "oz", title: "The Wonderful Wizard of Oz", chapters: 24, real: /\AChapter [IVXL]+ /, catalog: true },
  { file: "peter-and-wendy.epub", slug: "peter-and-wendy", title: "Peter and Wendy", chapters: 17, real: /\A[IVXL]+: /, catalog: false },
  { file: "the-hobbit.epub", slug: "the-hobbit", title: "The Hobbit", chapters: 19, real: /\ACHAPTER [IVXL]+:/, catalog: false }
].freeze

def new_session(url)
  session = Capybara::Session.new(:selenium_chrome_headless)
  session.config.app_host = url
  session.current_window.resize_to(1280, 1000)
  session
end

def settle
  attempts = 0
  begin
    yield
  rescue Selenium::WebDriver::Error::UnknownError
    attempts += 1
    retry if attempts < 3
    raise
  end
end

def chapter_rows(page)
  settle do
    page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll("li[id^='chapter_']")).map((item) => [
        item.id,
        item.querySelector("p.font-medium").textContent.trim(),
        item.querySelector("span.text-right").textContent.trim()
      ])
    JS
  end
end

def texts(page, css)
  settle { page.evaluate_script("Array.from(document.querySelectorAll(#{css.to_json})).map((node) => node.textContent.trim())") }
end

def sign_in(page, name)
  LibrarySetup.sign_in(page)
  settle { page.assert_text(name) }
end

def shot(page, out, name)
  page.save_screenshot(File.join(out, "#{name}.png"))
end

def log(out, line)
  puts line
  File.open(File.join(out, "results.txt"), "a") { |file| file.puts(line) }
end

File.write(File.join(out, "results.txt"), "")
alex = new_session(ENV.fetch("VERIFY_URL"))
sam = new_session(ENV.fetch("VERIFY_URL_SECOND"))
begin
  sign_in(alex, "Alex Rivera")
  alex.click_link("+ Add a book")
  alex.fill_in("Search by title or author", with: "Peter Pan")
  alex.click_button("Search")
  alex.assert_text("Nobody has added a book matching")
  link = alex.all(:link, "Search Project Gutenberg for “Peter Pan”", count: 2).first
  log(out, "gutenberg link on empty search: #{link[:href]} target=#{link[:target]}")
  shot(alex, out, "search-empty-gutenberg-link")

  BOOKS.each do |book|
    alex.visit("/books/new")
    alex.attach_file("book_file", File.join(books_dir, book[:file]), make_visible: true)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    alex.assert_text("Check the chapters of #{book[:title]}")
    seconds = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).round(2)
    entries = chapter_rows(alex).size
    log(out, "#{book[:slug]}: upload to chapter list #{seconds}s, #{entries} entries")
    shot(alex, out, "check-#{book[:slug]}-before")
    File.write(File.join(out, "check-#{book[:slug]}-before.txt"), alex.text)

    rows = chapter_rows(alex)
    extras = rows.filter_map { |id, title, _number| id if title !~ book[:real] }
    suggested = rows.map(&:first).select { |id| alex.has_css?("##{id} input:checked", wait: 0) }
    raise "#{book[:slug]}: expected exactly the non-chapters ticked on opening, saw #{suggested}" unless suggested == extras

    if book[:slug] == "peter-pan"
      second_real = rows.find { |_id, title, _number| title =~ book[:real] }.first
      alex.within("##{second_real}") { alex.check("remove_#{second_real}") }
      alex.assert_selector("##{second_real} input:checked")
      alex.within("##{second_real}") { alex.uncheck("remove_#{second_real}") }
      alex.assert_no_selector("##{second_real} input:checked")
      log(out, "#{book[:slug]}: ticked then unticked #{second_real}")
    end

    ticked = settle { alex.evaluate_script("document.querySelectorAll('input[name=\"remove_chapter_ids[]\"]:checked').length") }
    raise "#{book[:slug]}: expected #{extras.size} ticked, saw #{ticked}" unless ticked == extras.size

    still_there = chapter_rows(alex).size
    raise "#{book[:slug]}: ticking must not remove rows, saw #{still_there} of #{rows.size}" unless still_there == rows.size

    struck = settle { alex.evaluate_script("Array.from(document.querySelectorAll(\"li[id^='chapter_']\")).filter((item) => getComputedStyle(item.querySelector('.flex-1')).textDecorationLine.includes('line-through')).length") }
    raise "#{book[:slug]}: expected #{extras.size} struck rows, saw #{struck}" unless struck == extras.size

    log(out, "#{book[:slug]}: #{rows.size} entries, ticked #{ticked} non-chapters, #{struck} rows struck through, nothing deleted yet")
    alex.execute_script("window.scrollTo(0, 0)")
    shot(alex, out, "check-#{book[:slug]}-ticked")
    alex.click_button("Approve chapter list")
    alex.assert_text("#{book[:title]} is in your library.")

    saved = `psql "#{ENV.fetch("DATABASE_URL")}" -Atc "select position from chapters where book_id = (select id from books where title = '#{book[:title]}') order by position"`.split.map(&:to_i)
    raise "#{book[:slug]}: expected positions 1..#{book[:chapters]}, saw #{saved}" unless saved == (1..book[:chapters]).to_a

    log(out, "#{book[:slug]}: approved with #{saved.size} chapters numbered #{saved.first}..#{saved.last}")
    shot(alex, out, "approved-#{book[:slug]}")
  end

  alex.assert_no_text("Check chapters")
  alex.assert_selector("img[alt^='Cover of']", count: 4)
  alex.assert_selector("[data-cover]", count: 4)
  shot(alex, out, "library-grid")
  log(out, "library: 4 books with covers")

  sign_in(sam, "Sam Lee")
  sam.click_link("+ Add a book")
  sam.assert_text("Well-loved classics")
  shown = texts(sam, "ul li p.font-medium")
  raise "shortlist should hold the two catalog books, saw #{shown}" unless shown.sort == [ "Peter Pan", "The Wonderful Wizard of Oz" ]

  log(out, "second grown-up shortlist: #{shown.inspect}")
  shot(sam, out, "second-shortlist")

  { "peter and wendy" => false, "hobbit" => false, "tolkien" => false, "oz" => true, "barrie" => true }.each do |words, found|
    sam.visit("/books/new")
    sam.fill_in("Search by title or author", with: words)
    sam.click_button("Search")
    sam.assert_text(/Results for “#{Regexp.escape(words)}”|Nobody has added a book matching “#{Regexp.escape(words)}”/)
    results = texts(sam, "ul li p.font-medium")
    raise "search #{words.inspect}: expected found=#{found}, results=#{results}" unless results.any? == found

    log(out, "second grown-up searches #{words.inspect}: #{results.inspect}")
    shot(sam, out, "second-search-#{words.tr(' ', '-')}")
  end

  %w[ Peter\ Pan Wizard ].each do |words|
    sam.visit("/books/new")
    sam.fill_in("Search by title or author", with: words)
    sam.click_button("Search")
    sam.assert_text("Results for “#{words}”")
    sam.click_button("Add to my library")
    sam.assert_text("is in your library.")
    sam.assert_no_text("Check chapters")
  end
  shot(sam, out, "second-library")
  log(out, "second grown-up library: #{texts(sam, "li[id^='book_'] p.font-medium").inspect}")
  puts "ADD-BOOK PASS"
ensure
  alex.quit
  sam.quit
end
