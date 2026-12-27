require "capybara"
require "selenium-webdriver"
require "fileutils"
require_relative "slow_network"
require_relative "library_setup"

OUT = File.join(ENV.fetch("VERIFY_EVIDENCE"), ARGV.fetch(0, "upload"))
FILE = File.join(ENV.fetch("VERIFY_DIR"), "upload-twice.epub")
CHOOSE = "Choose an EPUB or PDF to upload"
BACKUP = "Upload the chosen file"

FileUtils.mkdir_p(OUT)
File.write("#{OUT}/results.txt", "")
Capybara.threadsafe = true
Capybara.run_server = false
Capybara.default_max_wait_time = 10
system("ruby", File.join(__dir__, "make_epub.rb"), FILE, "Upload Twice", "A. Writer", "3", exception: true)

def q(sql) = LibrarySetup.q(sql)
def books = q("select count(*) from books where title = 'Upload Twice'").to_i
def log(line) = (puts line; File.open("#{OUT}/results.txt", "a") { |file| file.puts line })

def waiting = q("select count(*) from pg_stat_activity where datname = current_database() and wait_event_type = 'Lock'").to_i

def eventually(seconds: 10)
  (seconds * 20).times do
    return true if yield

    sleep 0.05
  end
  false
end

def while_the_server_holds_uploads
  holder = IO.popen([ "psql", ENV.fetch("DATABASE_URL"), "-qAt" ], "r+")
  holder.puts("begin; lock table books in access exclusive mode; select 'held';")
  raise "the lock was not taken" unless holder.gets.to_s.strip == "held"

  yield
ensure
  holder.puts("commit;")
  holder.close
end

Capybara.register_driver(:chrome_that_does_not_wait) do |app|
  options = Selenium::WebDriver::Chrome::Options.new(page_load_strategy: :none)
  %w[ headless=new window-size=1280,1000 ].each { |argument| options.add_argument("--#{argument}") }
  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

page = Capybara::Session.new(:chrome_that_does_not_wait)
page.config.app_host = ENV.fetch("VERIFY_URL")
failures = 0
check = lambda do |label, passed|
  failures += 1 unless passed
  log("#{passed ? "ok  " : "FAIL"} #{label}")
end

picked_before_ready = lambda do
  page.visit("/books/new")
  page.assert_text(CHOOSE)
  page.execute_script("window.form = document.querySelector('form[enctype]'); window.place = form.parentElement; form.remove(); form.dataset.controller = ''; place.append(form)")
  page.attach_file("book_file", FILE, make_visible: true)
  page.execute_script("form.remove(); form.dataset.controller = 'file-upload'; place.append(form)")
  page.assert_selector(:button, BACKUP)
end
landed = -> { page.has_text?("Check the chapters of Upload Twice") }

begin
  LibrarySetup.sign_in(page)
  SlowNetwork.install(page)

  open_page = -> { page.visit("/books/new"); page.assert_text(CHOOSE) }

  2.times do |round|
    picked_before_ready.call
    before = books
    spot = page.evaluate_script("(() => { const b = document.querySelector('[data-file-upload-target=submit]'); b.scrollIntoView({ block: 'center' }); const r = b.getBoundingClientRect(); return { x: r.x + r.width / 2, y: r.y + r.height / 2 } })()")
    click = lambda do
      %w[ mousePressed mouseReleased ].each do |type|
        page.driver.browser.execute_cdp("Input.dispatchMouseEvent", type: type, x: spot["x"], y: spot["y"], button: "left", clickCount: 1)
      end
    end

    while_the_server_holds_uploads do
      click.call
      raise "the first upload never reached the server" unless eventually { waiting == 1 }

      click.call
      eventually(seconds: 2) { waiting > 1 }
    end
    arrived = landed.call
    eventually { waiting.zero? }
    eventually(seconds: 1) { books > before + 1 }
    added = books - before
    check.call("a second click while the server has the first upload adds no second book (added #{added}, run #{round + 1})", arrived && added == 1)
  end

  open_page.call
  page.execute_script("document.querySelector('form[enctype]').addEventListener('submit', (event) => event.preventDefault())")
  page.attach_file("book_file", FILE, make_visible: true)
  check.call("the button says Uploading… while the file is sent", page.has_text?("Uploading…") && page.has_css?("form[aria-busy=true]"))

  failing = {
    "offline" => { break: -> { SlowNetwork.offline(page, true) }, mend: -> { SlowNetwork.offline(page, false) } },
    "500" => { break: -> { q("alter table books rename to books_away") }, mend: -> { q("alter table books_away rename to books") } }
  }

  failing.each do |name, how|
    2.times do |round|
      open_page.call
      before = books
      how[:break].call
      page.attach_file("book_file", FILE, make_visible: true)
      page.has_no_text?(CHOOSE)
      page.has_no_text?("Uploading…")
      page.save_screenshot("#{OUT}/#{name}-#{round + 1}.png")
      how[:mend].call
      unchanged = books == before
      page.go_back
      open_page.call unless page.has_text?(CHOOSE, wait: 5)
      page.attach_file("book_file", FILE, make_visible: true)
      check.call("#{name}: nothing is saved, and going back and picking again adds one book (run #{round + 1})", unchanged && landed.call && books == before + 1)
    end
  end

  before = books
  open_page.call
  page.execute_script("document.querySelector('form[enctype] input[name=authenticity_token]').value = 'stale'")
  page.attach_file("book_file", FILE, make_visible: true)
  said = page.has_text?("This page was open too long.")
  check.call("stale token: says so, saves nothing and offers the button again", said && page.has_text?(CHOOSE) && books == before)

  open_page.call
  page.driver.browser.manage.delete_all_cookies
  page.attach_file("book_file", FILE, make_visible: true)
  check.call("expired session: lands on sign-in saying so, saves nothing", page.has_text?("You were signed out. Sign in again to carry on.") && books == before)
ensure
  page.quit
end

log(failures.zero? ? "UPLOAD PASS" : "UPLOAD FAIL (#{failures})")
exit(failures.zero? ? 0 : 1)
