require "capybara"
require "selenium-webdriver"
require "fileutils"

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
  page.visit("/")
  page.click_button("Sign in with Google")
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
  link = alex.find_link("Search Project Gutenberg for “Peter Pan”")
  log(out, "gutenberg link on empty search: #{link[:href]} target=#{link[:target]}")
  shot(alex, out, "search-empty-gutenberg-link")

  BOOKS.each do |book|
    alex.visit("/books/new")
    alex.attach_file("EPUB file", File.join(books_dir, book[:file]), make_visible: true)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    alex.click_button("Upload book")
    alex.assert_text("Check the chapters of #{book[:title]}")
    seconds = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).round(2)
    entries = chapter_rows(alex).size
    log(out, "#{book[:slug]}: upload to chapter list #{seconds}s, #{entries} entries")
    shot(alex, out, "check-#{book[:slug]}-before")
    File.write(File.join(out, "check-#{book[:slug]}-before.txt"), alex.text)

    extras = chapter_rows(alex).filter_map { |id, title, _number| id if title !~ book[:real] }
    extras.each do |id|
      alex.within("##{id}") { alex.click_button("Delete") }
      alex.assert_no_selector("##{id}")
    end

    rows = chapter_rows(alex)
    kept = rows.map { |_id, title, _number| title }
    numbers = rows.map { |_id, _title, number| number }
    raise "#{book[:slug]}: expected #{book[:chapters]} chapters, saw #{kept.size}" unless kept.size == book[:chapters]
    raise "#{book[:slug]}: positions not 1..n: #{numbers}" unless numbers == (1..book[:chapters]).map(&:to_s)

    log(out, "#{book[:slug]}: after deleting extras #{kept.size} chapters, first=#{kept.first.inspect} last=#{kept.last.inspect}")
    shot(alex, out, "check-#{book[:slug]}-after")
    File.write(File.join(out, "check-#{book[:slug]}-after.txt"), alex.text)
    alex.click_button("Approve #{book[:chapters]} chapters")
    alex.assert_text("#{book[:title]} is in your library.")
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
